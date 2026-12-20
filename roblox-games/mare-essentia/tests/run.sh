#!/usr/bin/env bash
# 로직 테스트 실행기. Luau CLI(luau, luau-analyze)가 PATH에 있거나 LUAU_DIR로 지정되어야 한다.
# Roblox 전용 require(script.Parent.X)를 문자열 require로 바꾼 사본에서 실행한다.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LUAU_DIR="${LUAU_DIR:-}"
LUAU="${LUAU_DIR:+$LUAU_DIR/}luau"
ANALYZE="${LUAU_DIR:+$LUAU_DIR/}luau-analyze"

# [개발 검사 범위] 장면 전용 및 정확한 자산 반입/장부 변경만 관련 검사로 제한한다.
# 미확인·서버·저장·일반 등록기·검사기 변경은 전체 검사.
qa_scope=full
scope_file="${MARE_QA_CHANGED_FILES:-}"
if [[ "${1:-}" == scope ]]; then scope_file="${2:-}"; fi
if [[ -n "$scope_file" && -s "$scope_file" ]]; then
  scene_changed=0
  scope_safe=1
  while IFS= read -r changed || [[ -n "$changed" ]]; do
    case "$changed" in
      roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau|roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau|roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau|roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NavalBattle.luau|roblox-games/mare-essentia/src/ReplicatedStorage/Shared/VoyageScene.luau)
        scene_changed=1;;
      # 기존 촬영 명령만 수정된 경우에도 장면 검사 경로에서 구문 및 관련 회귀를 실행한다.
      roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-qa-click.json|roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-holes.json|roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-villagers.json)
        scene_changed=1;;
      qa/mare-essentia-datastore-name.test.mjs|qa/mare-flow-story-menu.test.mjs|qa/company-roblox-dedicated-experience.test.mjs|qa/mare-resident-routes-animals.test.mjs) ;;
      *) scope_safe=0; break;;
    esac
  done < "$scope_file"
  if (( scope_safe && scene_changed )); then qa_scope=scene; fi
  # 백과 출처와 수집기만 바뀐 경우.
  wiki_source=roblox-games/mare-essentia/tools/encyclopedia-wiki-sources.json
  wiki_script=roblox-games/mare-essentia/tools/encyclopedia-wiki-bake.py
  wiki_changes="$(LC_ALL=C sort "$scope_file")"
  if [[ "$wiki_changes" == "$wiki_script"$'\n'"$wiki_source" || "$wiki_changes" == "$wiki_source" || "$wiki_changes" == "$wiki_script" ]]; then
    qa_scope=encyclopedia_content
  fi
  # 순수 원화 제작 문서만 바뀌면 게임 실행과 무관하다. 혼합/미확인 변경은 전체 검사.
  docs_only=1
  while IFS= read -r changed || [[ -n "$changed" ]]; do
    case "$changed" in
      roblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md|roblox-games/mare-essentia/docs/BRIEF_MAP.md|roblox-games/mare-essentia/docs/CARD_ART_PROMPTS.md|roblox-games/mare-essentia/docs/ENCYCLOPEDIA_BRIEF.md|roblox-games/mare-essentia/docs/EVENT_SCENES.md|roblox-games/mare-essentia/docs/READ_FIRST.md|roblox-games/mare-essentia/docs/VISUAL_REMAKE_BRIEF.md|roblox-games/mare-essentia/docs/card_battle/MOBILE_GRADE_BRIEF.md) ;;
      *) docs_only=0; break;;
    esac
  done < "$scope_file"
  if (( docs_only )) && [[ "$(LC_ALL=C sort -u "$scope_file" | wc -l)" == "$(wc -l < "$scope_file")" ]]; then
    qa_scope=art_docs
  fi
  # 거대한 Game.client 전체를 UI로 간주하지 않는다. 정확한 합성 병합 diff에서
  # 해도 지역표와 지도 표시 구간 이외의 바이트 및 서버 호출 관련 행이 불변일 때만 경량화한다.
  if [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau ]] &&
     [[ "${GITHUB_EVENT_NAME:-}" == pull_request ]] &&
     python3 - "$ROOT" <<'PY'
import difflib, pathlib, re, subprocess, sys
repo = pathlib.Path(sys.argv[1]).parents[1]
file = 'roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau'
def git(*args):
    return subprocess.check_output(['git', '-C', str(repo), *args], stderr=subprocess.DEVNULL)
def split(source):
    result = []
    for start, end in [('H.CHART_REGIONS = {', 'H.CHART_BY_PORT_REGION = {'),
                       ('function RENDERERS.map()', '\tlocal function addSelectedRoute()')]:
        if source.count(start) != 1 or source.count(end) != 1:
            raise ValueError('ambiguous map scope')
        left = source.index(start)
        right = source.index(end, left)
        result.append(source[left:right])
        source = source[:left] + start + '\n' + source[right:]
    return source, result
try:
    if git('diff', '--no-renames', '--name-status', 'HEAD^1', 'HEAD', '--').decode().strip() != 'M\t' + file:
        raise ValueError('unverified scope')
    old, a = split(git('show', 'HEAD^1:' + file).decode())
    new, b = split(git('show', 'HEAD:' + file).decode())
    if old != new:
        raise ValueError('outside presentation')
    sensitive = re.compile(r'\b(call|confirmSail|sail|openTab|FireServer|InvokeServer|RemoteEvent|RemoteFunction|require|loadstring|_G)\b|\bview\s*(?:\.|\[).*?(?<![=!<>~])=(?!=)')
    for before, after in zip(a, b):
        for line in difflib.ndiff(before.splitlines(), after.splitlines()):
            if line[:2] in ('+ ', '- ') and sensitive.search(line[2:]):
                raise ValueError('sensitive change')
except (OSError, ValueError, subprocess.CalledProcessError):
    sys.exit(1)
PY
  then qa_scope=map_ui; fi
  # 등록기와 등록 지시서만 변경된 정확한 PR: 기존 등록기·보안 검증은 유지하고 게임 전체 로직은 반복하지 않는다.
  if [[ "${GITHUB_EVENT_NAME:-}" == pull_request ]] &&
     [[ "$wiki_changes" == $'roblox-games/mare-essentia/docs/RULES.md\ntools/mare-essentia-upload-assets.mjs' ||
        "$wiki_changes" == 'tools/mare-essentia-upload-assets.mjs' ||
        "$wiki_changes" == $'qa/mare-dropbox-inbox.test.mjs\nroblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md\ntools/devloop/dropbox_inbox.py' ||
        "$wiki_changes" == $'roblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md\ntools/devloop/dropbox_inbox.py' ||
        "$wiki_changes" == 'tools/devloop/dropbox_inbox.py' ]]; then
    qa_scope=asset_registration
  fi
  # 카드 원화와 기존 입고 장부만 변경되면 기존 자산 검사만 실행한다.
  if [[ "${GITHUB_EVENT_NAME:-}" == pull_request ]] &&
     grep -Eq '^roblox-games/mare-essentia/assets/cardart/[a-zA-Z0-9_-]+\.(png|jpe?g)$' "$scope_file" &&
     ! grep -Evq '^roblox-games/mare-essentia/(assets/(cardart/[a-zA-Z0-9_-]+\.(png|jpe?g)(\.license\.json)?|APPROVED_IMAGES\.json|SOURCES\.md|dropbox-imported\.json)|docs/assets/dropbox_inbox_report\.md)$' "$scope_file"; then
    qa_scope=asset_registration
  fi
  # 보류 동물 원본의 기존 모델·증빙 쌍과 자산 지시서만 수정한 PR은 기존 자산 등록 검사로 분류한다.
  # 워크플로가 검증한 수정(M) 파일 목록만 사용한다. 혼합·누락·신규·삭제는 기존 전체 범위로 남긴다.
  if [[ "${GITHUB_EVENT_NAME:-}" == pull_request ]] &&
     grep -Fxq 'roblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md' "$scope_file" &&
     grep -Eq '^roblox-games/mare-essentia/assets/inbox-hold/Animals/[a-zA-Z0-9_-]+\.glb
  # 등록 회귀·색상·저장·타입·전투·주민·항구 스모크 검사는 유지한다.
  if [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/assets-wanted.json ]]; then
    qa_scope=asset_metadata
  elif [[ "$(LC_ALL=C sort "$scope_file")" == $'.github/workflows/owner-mare-essentia-assets.yml\nqa/vibe-engine-v8.test.mjs\nroblox-games/mare-essentia/assets/inbox-hold/People/resident-trial-review.json' ]]; then
    qa_scope=asset_metadata
  fi
fi
# [비공개 복장 제작] 실제 게임/등록/공용 학습 코드가 불변인 정확한 가공기 단독 수정.
# 변경 범위가 불명확하거나 삭제·신규·혼합 변경이면 원래 검사 범위를 유지한다.
if [[ -n "$scope_file" && -s "$scope_file" ]] &&
   [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/docs/production/rouen-wardrobe-v1/fit.py ]] &&
   [[ "${GITHUB_EVENT_NAME:-}" == pull_request || "${GITHUB_EVENT_NAME:-}" == push ]] &&
   [[ -n "${GITHUB_EVENT_PATH:-}" && -f "$GITHUB_EVENT_PATH" ]] &&
   python3 - "$ROOT" <<'PY'
import json, os, pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
file = 'roblox-games/mare-essentia/docs/production/rouen-wardrobe-v1/fit.py'
def git(*args):
    return subprocess.check_output(['git', '-C', str(root), *args], stderr=subprocess.DEVNULL).decode().strip()
try:
    event = json.loads(pathlib.Path(os.environ['GITHUB_EVENT_PATH']).read_text(encoding='utf-8'))
    if os.environ['GITHUB_EVENT_NAME'] == 'pull_request':
        pr = event['pull_request']
        base, head = pr['base']['sha'], pr['head']['sha']
        if pr['base']['ref'] != 'main' or not all(re.fullmatch(r'[0-9a-f]{40}', x) for x in (base, head)):
            raise ValueError('unknown PR scope')
        if git('rev-parse', 'HEAD^1') != base or git('rev-parse', 'HEAD^2') != head:
            raise ValueError('unverified merge parents')
    else:
        base, head = event['before'], event['after']
        if event['ref'] != 'refs/heads/main' or not all(re.fullmatch(r'[0-9a-f]{40}', x) for x in (base, head)):
            raise ValueError('unknown push scope')
        if git('rev-parse', 'HEAD') != head or git('rev-parse', 'HEAD^1') != base:
            raise ValueError('unverified push parents')
    if git('diff', '--no-ext-diff', '--no-renames', '--name-status', base, 'HEAD', '--') != 'M\t' + file:
        raise ValueError('not private wardrobe authoring only')
except (KeyError, OSError, ValueError, TypeError, subprocess.CalledProcessError):
    sys.exit(1)
PY
then
  qa_scope=wardrobe_authoring
fi
if [[ "${1:-}" == scope ]]; then printf '%s\n' "$qa_scope"; exit 0; fi

# 기존 로직 검사 단계에서 가공기 구문만 확인한다. 실제 가공·보안·권리·착용 검증은 기존 책임 실행기가 유지한다.
if [[ "$qa_scope" == wardrobe_authoring && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  python3 - "$ROOT/docs/production/rouen-wardrobe-v1/fit.py" <<'PY'
import ast, pathlib, sys
ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8'))
PY
  echo "MARE_DEVELOPMENT_QA_SCOPE=wardrobe_authoring"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_CODE_AND_ASSETS"
  exit 0
fi

# 문서만 변경된 정확한 PR은 기존 보안/전체 공통 검사에 맡기고 Luau 시뮬레이션을 반복하지 않는다.
if [[ "$qa_scope" == art_docs && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  echo "MARE_DEVELOPMENT_QA_SCOPE=art_docs"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_CODE_AND_ASSETS"
  exit 0
fi

if [[ "$qa_scope" == encyclopedia_content && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  python3 - "$ROOT" <<'PY'
import ast, json, pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
script = root / "tools/encyclopedia-wiki-bake.py"
ast.parse(script.read_text(encoding="utf-8"))
def unique(pairs):
    result = {}
    for key, title in pairs:
        if key in result or not re.fullmatch(r"[a-z][a-z0-9_]*", key):
            raise ValueError("invalid or duplicate encyclopedia card ID: " + key)
        if not isinstance(title, str) or not title.strip() or len(title) > 160 or re.search(r"[\x00-\x1f|#<>]", title):
            raise ValueError("invalid encyclopedia title: " + key)
        result[key] = title
    return result
mapping = json.loads((root / "tools/encyclopedia-wiki-sources.json").read_text(encoding="utf-8"), object_pairs_hook=unique)
catalog = json.loads(subprocess.check_output([sys.executable, str(script), "--catalog-report"], encoding="utf-8"))
knowledge = (root / "src/ReplicatedStorage/Shared/KnowledgeCards.luau").read_text(encoding="utf-8")
known = set(re.findall(r'^\s*\{\s*"([a-z][a-z0-9_]*)",\s*"[^"]+",\s*"[A-Za-z]+"', knowledge.split("\nlocal Articles:", 1)[0], re.M))
fiction = {card["id"] for card in catalog["game_fiction"]}
invalid = mapping.keys() - known | mapping.keys() & fiction
if invalid or not catalog["total"]:
    raise ValueError("invalid encyclopedia source keys: " + ", ".join(sorted(invalid)))
print("MARE_ENCYCLOPEDIA_SOURCE_CONTRACT=PASS")
PY
  echo "MARE_DEVELOPMENT_QA_SCOPE=encyclopedia_content"
  exit 0
fi

# 등록 도구 변경은 기존 Vibe QA의 JavaScript 구문·등록기 회귀와 보안 검사 대상이다.
# 이 실행기는 기존 자산 장부 검사만 수행하며 변경되지 않은 Luau 게임 로직은 실행하지 않는다.
if [[ "$qa_scope" == asset_registration && "${1:-}" == "" ]]; then
  echo "MARE_DEVELOPMENT_QA_SCOPE=asset_registration"
  echo "== 에셋 등록 검사 =="
  python3 "$ROOT/tools/devloop/asset_check.py" "$ROOT"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_LOGIC"
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/Shared" "$TMP/Services"
cp "$ROOT"/src/ReplicatedStorage/Shared/*.luau "$TMP/Shared/"
cp "$ROOT"/src/ServerScriptService/Services/*.luau "$TMP/Services/"
cp "$ROOT"/tests/*.luau "$TMP/"
# Roblox 엔진 전용 장면과 카드 UI는 CLI 타입 검사 대상에서 제외한다.
rm -f "$TMP"/Shared/PortScene.luau "$TMP"/Shared/VoyageScene.luau "$TMP"/Shared/FieldScene.luau "$TMP"/Shared/CommonVFX.luau "$TMP"/Shared/CommonMotion.luau "$TMP"/Shared/FieldMotion.luau "$TMP"/Shared/FieldMonsterVisual.luau "$TMP"/Shared/Pose.luau "$TMP"/Shared/Flags.luau "$TMP"/Shared/NavalBattle.luau "$TMP"/Shared/Sfx.luau "$TMP"/Shared/CardGallery.luau "$TMP"/Shared/DeckBuilder.luau "$TMP"/Shared/PortCultures.luau "$TMP"/Shared/CardSymbols.luau "$TMP"/Shared/CardTheme.luau "$TMP"/Shared/DiscoveryStage.luau "$TMP"/Shared/PlacementOverrides.luau "$TMP"/Shared/BattleButtonFx.luau "$TMP"/Shared/DevChecks.luau

sed -i -E 's/require\(script\.Parent\.([A-Za-z0-9]+)\)/require(".\/\1")/g' "$TMP"/Shared/*.luau "$TMP"/Services/*.luau

if [ "${1:-}" = "balance" ]; then
  (cd "$TMP" && "$LUAU" balance.luau)
  exit 0
fi

if [ "${1:-}" = "quality" ]; then
  (cd "$TMP" && "$LUAU" gen_quality.luau)
  exit 0
fi

if [ "${1:-}" = "catalog" ]; then
  (cd "$TMP" && "$LUAU" gen_catalog.luau)
  exit 0
fi

echo "MARE_DEVELOPMENT_QA_SCOPE=$qa_scope"
echo "MARE_DEVELOPMENT_QA_REQUIRED=SYNTAX,TYPE,CHANGED_FEATURE,DUPLICATE"

# [촬영 명령 선검사] 실제 Studio 슬롯을 사용하기 전에 변경된 촬영 명령의 Luau 구문을 검사한다.
# 전체 검증(변경 범위 불명)에서는 정본 자동검수 스크립트를 확인한다. 동일 코드만 한 번 컴파일한다.
COMPILE="${LUAU_DIR:+$LUAU_DIR/}luau-compile"
if ! command -v "$COMPILE" >/dev/null 2>&1 && [ ! -x "$COMPILE" ]; then
  echo "MARE_SYNTAX_COMPILER_MISSING" >&2; exit 1
fi
python3 - "$ROOT" "$COMPILE" "$scope_file" <<'PY'
import concurrent.futures, json, os, pathlib, subprocess, sys, tempfile
root = pathlib.Path(sys.argv[1])
compiler = sys.argv[2]
scope = pathlib.Path(sys.argv[3]) if sys.argv[3] else None
prefix = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/'
if scope and scope.is_file() and scope.stat().st_size:
    scripts = [root / 'tools/devloop/studio-scripts' / pathlib.Path(p).name
               for p in scope.read_text(encoding='utf-8').splitlines()
               if p.startswith(prefix) and p.endswith('.json') and not pathlib.Path(p).name.startswith('_')]
    scripts = [p for p in scripts if p.is_file()]
    if 'roblox-games/mare-essentia/tests/run.sh' in scope.read_text(encoding='utf-8').splitlines():
        scripts.append(root / 'tools/devloop/studio-scripts/mare-qa-click.json')
else:
    scripts = [root / 'tools/devloop/studio-scripts/mare-qa-click.json']
commands = {}
for script in sorted(set(scripts)):
    steps = json.loads(script.read_text(encoding='utf-8'))
    if not isinstance(steps, list):
        raise SystemExit(f'MARE_STUDIO_SCRIPT_INVALID={script.name}')
    for i, step in enumerate(steps):
        if step.get('type') in ('luau', 'click_from_luau'):
            code = step.get('code')
            if not isinstance(code, str) or not code.strip():
                raise SystemExit(f'MARE_STUDIO_COMMAND_INVALID={script.name}:{i}')
            commands.setdefault(code, []).append(f'{script.name}:{i}')
if commands:
    with tempfile.TemporaryDirectory() as temp:
        def check(item):
            i, (code, locations) = item
            file = pathlib.Path(temp) / f'{i}.luau'
            file.write_text(code, encoding='utf-8')
            result = subprocess.run([compiler, '--null', str(file)], capture_output=True, text=True)
            return locations, result.returncode, result.stderr or result.stdout
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
            failures = [(loc, msg) for loc, status, msg in pool.map(check, enumerate(commands.items())) if status]
        for locations, message in failures:
            print(f'MARE_STUDIO_COMMAND_SYNTAX_FAIL={",".join(locations)}: {message.strip()}', file=sys.stderr)
        if failures:
            raise SystemExit(1)
    print(f'MARE_STUDIO_COMMAND_SYNTAX_PASS=unique:{len(commands)} total:{sum(map(len, commands.values()))}')
else:
    print('MARE_STUDIO_COMMAND_SYNTAX=NO_CHANGED_SCRIPT')
PY

echo "== 린트(반복 실수 패턴) =="
LINT="$ROOT/../../tools/devloop/lint_luau.py"
bash "$ROOT/tests/lint_selftest.sh" "$LINT"
python3 "$LINT" "$ROOT"
if git -C "$ROOT" rev-parse --verify -q origin/main >/dev/null 2>&1; then
  python3 "$LINT" "$ROOT" --diff origin/main || echo "경고: 변경분 린트 위반(기본 도형·디버그 출력 추가) — 검토 필요"
fi

echo "== 에셋 등록 검사 =="
python3 "$ROOT/tools/devloop/asset_check.py" "$ROOT"

# [런던 등록 회귀] 등록기·자산 변경과 전체 검증에서는 기존 등록기를 그대로 검증한다.
if [[ "$qa_scope" != scene ]]; then
echo "== 런던 GLB 등록 검사 회귀 =="
python3 - "$ROOT/../../tools/devloop/register_asset.py" <<'PY'
import hashlib, json, pathlib, struct, subprocess, sys, tempfile
registrar = pathlib.Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as tmp:
    base = pathlib.Path(tmp)
    root = base / "mare-essentia"
    inbox = root / "assets/inbox/Town"
    town = root / "assets/town"
    inbox.mkdir(parents=True)
    town.mkdir()
    policy = base / "company-learning"
    policy.mkdir()
    (policy / "platform-release-roadmap.json").write_text(json.dumps({
        "livingMotionVisualQualityContract": {"assetAdaptation": {"contentSafety": {"blockedAssets": []}}}
    }))
    original = town / "original.glb"
    original.write_bytes(b"original-source-fixture")
    source = str(original)
    digest = lambda b: hashlib.sha256(b).hexdigest()
    blob = lambda b: hashlib.sha1(("blob %d\0" % len(b)).encode() + b).hexdigest()
    (root / "assets-registered.json").write_text(json.dumps({"assets": {
        "Town/original": {"source": source, "license": "CC0-1.0", "usePermissionGranted": True}
    }}))
    (root / "assets/SOURCES.md").touch()
    model = inbox / "london_test.glb"
    proof = model.with_suffix(".glb.license.json")
    def make_model(count=3):
        document = {"nodes": [{"mesh": 0}], "meshes": [{"primitives": [{"indices": 0}]}],
                    "accessors": [{"count": count}]}
        chunk = json.dumps(document).encode()
        chunk += b" " * (-len(chunk) % 4)
        binary = struct.pack("<II", 4, 0x004e4942) + b"\0" * 4
        return struct.pack("<4sIIII", b"glTF", 2, 20 + len(chunk) + len(binary), len(chunk), 0x4e4f534a) + chunk + binary
    data = make_model()
    model.write_bytes(data)
    meta = {"license": "CC0-1.0", "author": "fixture", "source": "https://example.com/source",
            "sha256": digest(data), "bytes": len(data), "triangles": 1, "derived": True,
            "modification": "fixture", "originalFiles": [{"repositoryPath": source,
            "license": "CC0-1.0", "originalUrl": "https://example.com/source",
            "sha256": digest(original.read_bytes()), "gitBlobSha1": blob(original.read_bytes())}]}
    def run(expected, marker=None, dry=True, partial=False):
        args = [sys.executable, "-O", str(registrar), str(root), "--kind=Town", "--prefix=london_"]
        if dry: args.append("--dry-run")
        if partial: args.append("--allow-partial")
        result = subprocess.run(args, cwd=base, capture_output=True, text=True)
        if result.returncode != expected or (marker and marker not in result.stdout):
            raise SystemExit("MARE_LONDON_REGISTRATION_REGRESSION: " + result.stdout + result.stderr)
        if dry and not model.exists():
            raise SystemExit("MARE_LONDON_DRY_RUN_MUTATED_SOURCE")
    proof.write_text(json.dumps(meta))
    run(0)
    proof.write_text(json.dumps(dict(meta, triangles=2)))
    run(1, "ASSET_TRIANGLE_COUNT_MISMATCH")
    proof.write_text("{")
    run(1, "라이선스 증빙 읽기 실패")
    bad = make_model(4)
    model.write_bytes(bad)
    proof.write_text(json.dumps(dict(meta, sha256=digest(bad), bytes=len(bad))))
    run(1, "ASSET_TRIANGLE_LAYOUT_INVALID")
    model.write_bytes(data)
    proof.write_text(json.dumps(dict(meta, sha256="0" * 64)))
    run(1, "ASSET_BINARY_HASH_OR_SIZE_MISMATCH")
    proof.write_text(json.dumps(meta))
    duplicate = town / "duplicate.glb"
    duplicate.write_bytes(data)
    run(1, "중복")
    duplicate.unlink()
    # 한 건이 실패해도 합격 원본만 이동하고 거부 원본·증빙은 그대로 둔다.
    rejected = inbox / "london_rejected.glb"
    rejected_data = make_model(6)
    rejected.write_bytes(rejected_data)
    rejected_proof = rejected.with_suffix(".glb.license.json")
    rejected_meta = dict(meta, sha256=digest(rejected_data), bytes=len(rejected_data), triangles=3)
    rejected_proof.write_text(json.dumps(rejected_meta))
    run(1, "ASSET_TRIANGLE_COUNT_MISMATCH", dry=False)
    if not model.exists(): raise SystemExit("MARE_LONDON_STRICT_GATE_MUTATED_SOURCE")
    run(0, "MARE_LONDON_STAGING_PARTIAL: ready=1 rejected=1", dry=False, partial=True)
    if rejected.read_bytes() != rejected_data or json.loads(rejected_proof.read_text()) != rejected_meta or (town / rejected.name).exists():
        raise SystemExit("MARE_LONDON_REJECTED_SOURCE_NOT_PRESERVED")
    if (root / "assets/SOURCES.md").read_text():
        raise SystemExit("MARE_LONDON_UNREGISTERED_SOURCE_LEDGER_WRITE")
    if model.exists() or proof.exists() or (town / model.name).read_bytes() != data or not (town / proof.name).exists():
        raise SystemExit("MARE_LONDON_VALIDATED_SOURCE_NOT_STAGED")
    # 기존 런던 회귀에 전체 항구의 실제 입고 선별과 부분 성공을 추가한다.
    docs = root / "docs"
    (docs / "ports").mkdir(parents=True)
    # Keep the synthetic registrar root aligned with the exact Town scope inputs.
    (docs / "residents").mkdir()
    (docs / "residents/OUTFIT_SPEC.md").write_text("| iberia | test culture |\n", encoding="utf-8")
    (docs / "ports/CULTURE_SET.md").write_text("| `bld_well` | test Town slot |\n", encoding="utf-8")
    (docs / "port_asset_prompts.csv").write_text(
        "port_id,port,asset_id\namsterdam,Amsterdam,amsterdam_house_2\n", encoding="utf-8")
    (docs / "ports/amsterdam.md").write_text(
        "#### `amsterdam_bank_1` — bank\n#### `amsterdam_guild_1` — guild\n#### `amsterdam_workers` — workers\n",
        encoding="utf-8")
    def port_fixture(name, count, recorded=None):
        target = inbox / (name + ".glb")
        binary = make_model(count)
        target.write_bytes(binary)
        target.with_suffix(".glb.license.json").write_text(json.dumps(dict(meta,
            sha256=digest(binary), bytes=len(binary), triangles=count // 3 if recorded is None else recorded)))
        return target
    valid = [port_fixture("amsterdam_house_2", 9), port_fixture("amsterdam_bank_1", 12)]
    wrong = port_fixture("amsterdam_guild_1", 15, 99)
    excluded = [port_fixture("amsterdam_workers", 18), port_fixture("amsterdam_unknown_test", 21)]
    args = [sys.executable, "-O", str(registrar), str(root), "--kind=Town", "--port-assets"]
    result = subprocess.run(args + ["--dry-run"], cwd=base, capture_output=True, text=True)
    if result.returncode != 1 or "ASSET_TRIANGLE_COUNT_MISMATCH" not in result.stdout or not all(x.exists() for x in valid + [wrong] + excluded):
        raise SystemExit("MARE_PORT_STRICT_REGRESSION: " + result.stdout + result.stderr)
    result = subprocess.run(args + ["--allow-partial"], cwd=base, capture_output=True, text=True)
    if result.returncode != 0 or "MARE_PORT_STAGING_PARTIAL: ready=2 rejected=2" not in result.stdout:
        raise SystemExit("MARE_PORT_PARTIAL_REGRESSION: " + result.stdout + result.stderr)
    for model in valid:
        if model.exists() or model.with_suffix(".glb.license.json").exists() or not (town / model.name).is_file() or not (town / (model.name + ".license.json")).is_file():
            raise SystemExit("MARE_PORT_VALID_SOURCE_NOT_STAGED:" + model.name)
    for model in [wrong] + excluded:
        if not model.is_file() or not model.with_suffix(".glb.license.json").is_file() or (town / model.name).exists():
            raise SystemExit("MARE_PORT_REJECTED_OR_OUT_OF_SCOPE_MUTATED:" + model.name)
    if (root / "assets/SOURCES.md").read_text():
        raise SystemExit("MARE_PORT_UNREGISTERED_SOURCE_LEDGER_WRITE")
print("MARE_PORT_REGISTRATION_REGRESSION=PASS")
print("MARE_LONDON_REGISTRATION_REGRESSION=PASS")
PY
else
  echo "MARE_QA_DEFERRED=UNRELATED_REGISTRATION_FIXTURE:FULL_MAIN_OR_RELEASE"
fi

# [전투 화면 회귀] Roblox 전용 3D 장면은 엔진 실행 대신 원본 Luau 문법을 컴파일 검증한다.
# 원래 클라이언트 검사·병합 충돌 검사 유지, 새 우회 실행기 없이 기존 테스트에서 직접 확인.
if grep -n '^<<<<<<<\|^>>>>>>>' "$ROOT"/src/StarterPlayer/*.luau "$ROOT"/src/ReplicatedStorage/Shared/*.luau "$ROOT"/src/ServerScriptService/*.luau "$ROOT"/src/ServerScriptService/Services/*.luau; then
  echo "병합 충돌 표식이 남아 있어요"; exit 1
fi
if command -v "$COMPILE" >/dev/null 2>&1 || [ -x "$COMPILE" ]; then
  echo "== 클라이언트·전투 장면 컴파일 검사 =="
  "$COMPILE" --null "$ROOT/src/StarterPlayer/Game.client.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/FieldScene.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/PortScene.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/CardSymbols.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/CardTheme.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/VoyageScene.luau" >/dev/null
  # 장면 전용 검사에는 위의 기존 책임 파일만 컴파일한다. 전체 모드에서 다른 원본도 검증한다.
  if [[ "$qa_scope" != scene ]]; then
  while IFS= read -r -d '' source; do
    case "$source" in
      "$ROOT/src/StarterPlayer/Game.client.luau"|"$ROOT/src/ReplicatedStorage/Shared/FieldScene.luau"|"$ROOT/src/ReplicatedStorage/Shared/PortScene.luau"|"$ROOT/src/ReplicatedStorage/Shared/Pose.luau"|"$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau"|"$ROOT/src/ReplicatedStorage/Shared/CardSymbols.luau"|"$ROOT/src/ReplicatedStorage/Shared/CardTheme.luau"|"$ROOT/src/ReplicatedStorage/Shared/VoyageScene.luau") continue;;
    esac
    "$COMPILE" --null "$source" >/dev/null
  done < <(find "$ROOT/src" -type f -name '*.luau' -print0)
  fi
else
  echo "MARE_SYNTAX_COMPILER_MISSING" >&2; exit 1
fi

echo "== 해전 보상 장부 통합 회귀 검사 =="
python3 - "$ROOT/src/StarterPlayer/Game.client.luau" "$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau" <<'PY'
from pathlib import Path
import sys
client, naval = (Path(p).read_text(encoding="utf-8") for p in sys.argv[1:])
assert 'sheet.Name = "NavalSettlement"' not in naval, "MARE_DUPLICATE_NAVAL_REWARD_UI"
assert 'local receipts = opts.onSettle()' in naval and 'opts.onDone(math.floor(flair), replay == true)' in naval, "MARE_NAVAL_SETTLEMENT_CALLBACK"
assert 'action == "ResolveBattle" and result.ok and view.lastBattle and view.lastBattle.pending == false' in client, "MARE_NAVAL_REWARD_UNVERIFIED_RESPONSE"
assert 'H.checkQuestResults(naval, result.message, rewardPick)' in client and 'bossReward.naval = report' in client, "MARE_NAVAL_REWARD_QUEUE_BINDING"
assert 'fresh[1].rewardPick = rewardPick' in client and 'pickBox.Name = "QuestRewardCardPick"' in client, "MARE_NAVAL_REWARD_PICK_LEDGER"
assert 'H.call("CardPick", { index = index })' in client and 'table.concat(pending, ",") ~= pickKey' in client, "MARE_NAVAL_REWARD_PICK_SERVER"
assert 'H.deckPickShown' not in client, "MARE_NAVAL_DUPLICATE_DECK_POPUP"
assert 'd.naval.coinsDelta' in client and 'd.naval.fameDelta' in client and 'report.hullBefore, report.hullAfter, report.crewBefore, report.crewAfter' in client, "MARE_NAVAL_REWARD_METRICS"
assert 'while player.Parent and H.questResultQueueRunning and not inField and currentTab == returnTab and main.Visible do' in client, "MARE_NAVAL_REWARD_NEXT_WAVE_GUARD"
PY

echo "== 항해 중 항구 3D 연출 중단 회귀 검사 =="
python3 - "$ROOT/src/ReplicatedStorage/Shared/PortScene.luau" <<'PY'
from pathlib import Path
import sys
source = Path(sys.argv[1]).read_text(encoding="utf-8")
walk = source.index('local walkConn = RunService.PreSimulation:Connect(function(deltaTime)')
ship = source.index('local conn = RunService.Heartbeat:Connect(function()', walk)
walker_block = source[walk:source.index('local now = os.clock()', walk)]
ship_block = source[ship:source.index('local t = os.clock() - t0', ship)]
if 'if not folder.Parent or workspace:GetAttribute("VoyageActive") then return end' not in walker_block:
    raise SystemExit("MARE_PORT_OFFSCREEN_NPC_GUARD_MISSING")
if 'if not folder.Parent then return end' not in ship_block:
    raise SystemExit("MARE_PORT_DESTROYED_VISUAL_GUARD_MISSING")
if 'if workspace:GetAttribute("VoyageActive") then\n\t\t\tif not wasVoyageActive then\n\t\t\t\tsetFoam(0)\n\t\t\t\twasVoyageActive = true\n\t\t\tend\n\t\t\treturn\n\t\tend' not in ship_block:
    raise SystemExit("MARE_PORT_OFFSCREEN_SHIP_WAKE_NOT_STOPPED")
if 'wasVoyageActive = false' not in source:
    raise SystemExit("MARE_PORT_WAKE_MUST_RESET_AFTER_VOYAGE")
if 'folder.Destroying:Connect(function()\n\t\twalkConn:Disconnect()' not in source:
    raise SystemExit("MARE_PORT_NPC_CONNECTION_CLEANUP_MISSING")
if 'folder.Destroying:Connect(function()\n\t\tconn:Disconnect()' not in source:
    raise SystemExit("MARE_PORT_SHIP_CONNECTION_CLEANUP_MISSING")
# [항구 조명] 원래 주야 변화와 창문 조명은 유지하되 파괴/이탈된 조명 참조만 제거한다.
climate = source.index('local climateConn = RunService.Heartbeat:Connect(function()')
window = source[climate:source.index('if snow then', source.index('if rays then rays.Intensity', climate))]
if 'for index = #lights, 1, -1 do' not in window:
    raise SystemExit("MARE_PORT_REMOVED_LIGHT_PRUNE_LOOP_MISSING")
if 'if not entry.light:IsDescendantOf(folder) then\n\t\t\t\ttable.remove(lights, index)' not in window:
    raise SystemExit("MARE_PORT_REMOVED_LIGHT_REFERENCE_NOT_RELEASED")
if 'entry.light.Brightness = entry.brightness * (0.16 + 2.15 * night)' not in window:
    raise SystemExit("MARE_PORT_DAY_NIGHT_LIGHT_CYCLE_CHANGED")
if 'window.Transparency = math.clamp(0.92 - night * 0.78, 0.14, 0.92)' not in window:
    raise SystemExit("MARE_PORT_WINDOW_NIGHT_GLOW_CHANGED")
# [승인된 모델] 원래 Loader에서 실측 3축 크기·NaN·무한값을 감사하고 원본 모델은 교체하지 않는다.
root = Path(sys.argv[1]).parents[3]
loader = (root / "src/ServerScriptService/AssetLoader.server.luau").read_text(encoding="utf-8")
if 'pcall(model.GetBoundingBox, model)' not in loader:
    raise SystemExit("MARE_MODEL_REAL_BOUNDS_AUDIT_MISSING")
if 'bounds.X > 0.0001 and bounds.Y > 0.0001 and bounds.Z > 0.0001' not in loader:
    raise SystemExit("MARE_MODEL_EMPTY_GEOMETRY_CHECK_MISSING")
if 'bounds.X < math.huge and bounds.Y < math.huge and bounds.Z < math.huge' not in loader:
    raise SystemExit("MARE_MODEL_INVALID_GEOMETRY_CHECK_MISSING")
if 'if studioAudit then\n\t\t\t\t\t\tgeometryChecked += 1' not in loader:
    raise SystemExit("MARE_MODEL_AUDIT_MUST_NOT_ALTER_LIVE_GAME")
if 'MareModelGeometryAuditState' not in loader or 'MareModelGeometryAudit' not in loader:
    raise SystemExit("MARE_MODEL_GEOMETRY_AUDIT_RESULT_MISSING")
# [R15 보정] 기존 관절을 중복 생성하지 않으면서 부족한 관절과 180도 뒤집힌 팔을 복구한다.
pose = (root / "src/ReplicatedStorage/Shared/Pose.luau").read_text(encoding="utf-8")
if 'if joints < 15 and humanoid and not hasNativeConstraints then' not in pose:
    raise SystemExit("MARE_R15_INCOMPLETE_JOINT_REPAIR_REQUIRED")
if 'and not p1:FindFirstChild(link[1]) then' not in pose:
    raise SystemExit("MARE_R15_EXISTING_JOINT_MUST_BE_PRESERVED")
if 'if axis.Magnitude < 1e-4 then\n\t\taxis = Vector3.new(1, 0, 0)' not in pose:
    raise SystemExit("MARE_R15_OPPOSITE_ARM_AXIS_REPAIR_REQUIRED")
if 'if angle < 0.15 then' not in pose:
    raise SystemExit("MARE_R15_NEUTRAL_ARM_POSE_MUST_BE_PRESERVED")
print("MARE_PORT_OFFSCREEN_VISUAL_GATE=PASS")
print("MARE_PORT_LIGHT_LIFECYCLE=PASS")
print("MARE_MODEL_GEOMETRY_AND_R15_REPAIR=PASS")
PY

echo "== 기존 장신구 실제 가시 상태 검사 =="
python3 - "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" "$TMP/accessory_visibility.luau" <<'PY'
import pathlib, sys
pose = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
start = pose.index("-- [기존 장신구 실측]")
end = pose.index("-- [검증용 진단]", start)
block = pose[start:end]
# 실제 수염 분류표도 함께 추출하여 독립 실행 시 원본과 동일한 분류를 검증한다.
beard_start = pose.index("local NPC_BEARD_FIT = {")
beard_end = pose.index("local NPC_CULTURE_BEARD = {", beard_start)
beard_fit = pose[beard_start:beard_end]
prelude = '''
-- Use the production headwear visibility rule in this isolated Pose excerpt.
local Pose = {ResidentHeadwear = require("./Shared/ResidentHeadwear")(
    {new = function(x, y, z) return {X = x, Y = y, Z = z} end},
    {fromRGB = function(r, g, b) return {R = r / 255, G = g / 255, B = b / 255} end}
)}
local function slot(name, transparency, localTransparency)
    local part = {Transparency = transparency, LocalTransparencyModifier = localTransparency}
    function part:IsA(kind) return kind == "BasePart" end
    local worn = {Name = name}
    function worn:IsA(kind) return kind == "Model" end
    function worn:GetDescendants() return {part} end
    return worn
end
local function inspect(children, accessory)
    local attrs = {NpcVisibleAccessoryMesh = "stale", NpcExternalAccessorySelected = "stale"}
    local model = {}
    function model:GetChildren() return children end
    function model:SetAttribute(key, value) attrs[key] = value end
    local npcOutfit, accessoryVisible = true, 99
'''
postlude = '''
    return accessoryVisible, attrs.NpcVisibleAccessoryMesh, attrs.NpcExternalAccessorySelected
end
local hat = slot("R15Asset_acc_feather_hat_Head", 0, 0)
local old = slot("R15Asset_cc0_ring_1_RightHand", 0, 1)
local beard = slot("R15Asset_hair_beard_Head", 0, 0)
local hidden = slot("R15Asset_acc_ribbon_bow_Head", 1, 0)
local n, visible, external = inspect({old, hat, beard, hidden}, {"acc_feather_hat", "Head"})
assert(n == 2 and visible == "acc_feather_hat" and external == nil)
n, visible, external = inspect({old, hidden}, {"cc0_ring_1", "RightHand"})
assert(n == 0 and visible == nil and external == nil)
local ring = slot("R15Asset_cc0_ring_1_RightHand", 0, 0)
n, visible, external = inspect({hat, ring}, {"cc0_ring_1", "RightHand"})
assert(n == 2 and visible == "cc0_ring_1" and external == "cc0_ring_1")
n, visible, external = inspect({hat, old}, {"cc0_ring_1", "RightHand"})
assert(n == 1 and visible == "acc_feather_hat" and external == nil)
n, visible, external = inspect({beard}, nil)
assert(n == 1 and visible == nil and external == nil)
for _, name in {"hair_mustache", "hair_goatee", "hair_beard_long", "hair_beard_curly", "hair_beard_split", "hair_beard_coiled"} do
    local variant = slot("R15Asset_" .. name .. "_Head", 0, 0)
    n, visible, external = inspect({variant}, nil)
    assert(n == 1 and visible == nil and external == nil, name)
    n, visible, external = inspect({slot("R15Asset_" .. name .. "_Head", 0, 1)}, nil)
    assert(n == 0 and visible == nil and external == nil, name)
end
print("MARE_EXISTING_ACCESSORY_VISIBILITY=PASS")
'''
pathlib.Path(sys.argv[2]).write_text(beard_fit + prelude + block + postlude, encoding="utf-8")
PY
(cd "$TMP" && "$LUAU" accessory_visibility.luau)

echo "== 무기 연타·아이콘 스킬·저장 회귀 검사 =="
(cd "$ROOT/../.." && node --test qa/mare-essentia-datastore-name.test.mjs)

echo "== 최상위 local 한도(레지스터 200) =="
# 클라이언트 진입 스크립트는 최상위 local 이 200을 넘으면 컴파일 자체가 실패한다(게임 화면이 안 뜸).
# 여유가 3 미만이면 실패: python3 tools/luau_local_budget.py fix <파일> 로 자동 조절하거나 새 변수는 do 블록/H 테이블에.
if command -v "$COMPILE" >/dev/null 2>&1 || [ -x "$COMPILE" ]; then
  LUAU_COMPILE="$(command -v "$COMPILE" || echo "$COMPILE")" python3 "$ROOT/tools/luau_local_budget.py" check "$ROOT/src/StarterPlayer/Game.client.luau" --min 3
fi
echo "== 256색 자산 금지 =="
# 2026-11-24 오너 지시: 256색(팔레트·감색) 원화·UI 자산 등록 금지. 옛 자산은 docs/assets/legacy_256color.txt 교체 대상.
if [[ "${GITHUB_EVENT_NAME:-}" == pull_request && -n "${GITHUB_SHA:-}" &&
      "$(git -C "$ROOT" rev-parse HEAD)" == "$GITHUB_SHA" ]] &&
   git -C "$ROOT" rev-parse --verify 'HEAD^2' >/dev/null 2>&1 &&
   git -C "$ROOT" diff --quiet HEAD^1 HEAD -- \
     ':(top,glob,icase)**/*.png' ':(top,glob,icase)**/*.jpg' ':(top,glob,icase)**/*.jpeg' \
     ':(top)roblox-games/mare-essentia/assets-registered.json' \
     ':(top)roblox-games/mare-essentia/docs/assets/legacy_256color.txt' \
     ':(top)tools/devloop/asset_color_check.py'; then
  echo "MARE_QA_DEFERRED=UNCHANGED_ASSET_COLOR:FULL_MAIN_OR_RELEASE"
elif python3 -c "import PIL" >/dev/null 2>&1; then
  python3 "$ROOT/../../tools/devloop/asset_color_check.py" "$ROOT"
else
  echo "PIL 없음: 256색 검사 건너뜀"
fi
echo "== 타입 검사 =="
"$ANALYZE" "$TMP"/Shared/*.luau "$TMP"/Services/*.luau "$TMP/logic.test.luau" "$TMP/knowledge_battle.test.luau" "$TMP/action_combat.test.luau" "$TMP/economy.test.luau" "$TMP/jobskills.test.luau" "$TMP/weapons.test.luau" "$TMP/resident_life.test.luau" "$TMP/resident_sim.test.luau" "$TMP/save_compat.test.luau" "$TMP/save_fixtures.luau" "$TMP/story_links.test.luau" "$TMP/economy_sim.luau" "$TMP/tts_budget.test.luau" "$TMP/naval_sim.luau"
echo "OK"

# 독립 검사 18개를 CPU 수에 맞춘 최대 7개 슬롯에서 실행한다. 동일 소스에서 성공한 검사는 반복하지 않는다.
# 실제 CI 8분할 405초 대비 기존 4분할 294초: 추가 분할에 따른 중복 초기화 비용을 피한다.
# 시간 초과만 재검사 성공으로 복구할 수 있다. 실제 단언 실패는 재검사 결과와 무관하게 차단한다.
# 해도 표시만 바뀐 PR: 앞의 문법·타입·등록·저장 관련 정적 회귀는 유지하고
# 기존 메뉴/해도 회귀를 실행한다. 게임 전체 시뮬레이션은 main 및 출시에서 유지.
if [[ "$qa_scope" == map_ui ]]; then
  (cd "$ROOT/../.." && node --test qa/mare-flow-story-menu.test.mjs)
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_SIMULATION:FULL_MAIN_OR_RELEASE"
  exit 0
fi
echo "== 독립 로직 테스트 동적 병렬 검사 =="
logic_started=$SECONDS
LOG_DIR="${MARE_LOG_DIR:-$TMP/logic-logs}"
mkdir -p "$LOG_DIR"
git -C "$ROOT" rev-parse HEAD > "$LOG_DIR/source.sha"
printf 'case\tattempt\texit\tseconds\n' > "$LOG_DIR/summary.tsv"
# 같은 실행의 직전 회차에서 동일 체크아웃·범위·실행기가 검증된 경우에만 재사용한다.
previous="${MARE_PREVIOUS_LOG_DIR:-}"
run_id="${GITHUB_RUN_ID:-local}"
run_attempt="${GITHUB_RUN_ATTEMPT:-1}"
reuse=0
source_sha="$(cat "$LOG_DIR/source.sha")"
if [[ "${GITHUB_ACTIONS:-}" == true && "$run_id" =~ ^[0-9]+$ && "$run_attempt" =~ ^[1-9][0-9]*$ ]]; then
  luau_sha="$(sha256sum < "$(command -v "$LUAU")")"
  printf '%s\n' "$source_sha" "$run_id" "$run_attempt" "$qa_scope" "$luau_sha" > "$LOG_DIR/identity"
  if (( run_attempt > 1 )) && [[ -n "$previous" && -f "$previous/identity" ]]; then
    expected="$(printf '%s\n' "$source_sha" "$run_id" "$((run_attempt - 1))" "$qa_scope" "$luau_sha")"
    if [[ "$(cat "$previous/identity")" == "$expected" ]]; then reuse=1; fi
  fi
fi

run_logic_case() {
  local name="$1" attempt="$2" started=$SECONDS status
  local -a args
  case "$name" in
    core) args=(logic.test.luau -a core);;
    nations) args=(logic.test.luau -a nations);;
    view-[1-4]) args=(logic.test.luau -a views "${name#view-}" 4);;
    action_combat|weapons|save_compat|tts_budget|knowledge_battle|jobskills|resident_life|resident_sim|story_links|economy)
      args=("$name.test.luau");;
    economy_sim|naval_sim) args=("$name.luau");;
    *) echo "MARE_UNKNOWN_LOGIC_CASE=$name" >&2; return 1;;
  esac
  local log="$LOG_DIR/$name.$attempt.log" result="$LOG_DIR/$name.$attempt.status"
  local proof="$LOG_DIR/$name.$attempt.sha256" prior_name prior_attempt prior_status prior_elapsed digest
  local -a codes
  rm -f "$result" "$proof" "$log" || return 1
  if (( reuse )) && [[ "$attempt" == first && -f "$previous/$name.first.status" && -f "$previous/$name.first.log" && -f "$previous/$name.first.sha256" ]]; then
    if IFS=$'\t' read -r prior_name prior_attempt prior_status prior_elapsed < "$previous/$name.first.status" &&
       [[ "$prior_name" == "$name" && "$prior_attempt" == first && "$prior_status" == 0 && "$prior_elapsed" =~ ^[0-9]+$ ]] &&
       digest="$(cat "$previous/$name.first.status" "$previous/$name.first.log" | sha256sum)" &&
       [[ "$digest" == "$(cat "$previous/$name.first.sha256")" ]]; then
      cp "$previous/$name.first.log" "$log" && cp "$previous/$name.first.status" "$result" && cp "$previous/$name.first.sha256" "$proof" || return 1
      echo "MARE_CASE_REUSED=$name source=$source_sha run=$run_id attempt=$((run_attempt - 1))"
      return 0
    fi
  fi
  printf 'MARE_CASE_BEGIN=%s ATTEMPT=%s\n' "$name" "$attempt"
  if (cd "$TMP" && timeout --verbose --kill-after=15s 600s stdbuf -oL -eL "$LUAU" "${args[@]}") 2>&1 | tee "$log" | sed -u "s/^/[$name:$attempt] /"; then
    codes=("${PIPESTATUS[@]}")
  else
    codes=("${PIPESTATUS[@]}")
  fi
  status="${codes[0]}"
  if [[ "${codes[1]}" != 0 || "${codes[2]}" != 0 ]]; then status=125; fi
  printf '%s\t%s\t%s\t%s\n' "$name" "$attempt" "$status" "$((SECONDS - started))" > "$result" || return 1
  if (( status == 0 )); then
    cat "$result" "$log" | sha256sum > "$proof" || return 1
  fi
  printf 'MARE_CASE_END=%s ATTEMPT=%s EXIT=%s SECONDS=%s\n' "$name" "$attempt" "$status" "$((SECONDS - started))"
}

# [논리 검사 병렬화] 긴 시뮬레이션부터 시작하고 빈 슬롯에 다음 독립 사례를 넣는다.
# CPU 수에 맞춰 동시 실행을 제한하되 기존 최대 7개와 전수 검사 범위를 유지한다.
cases=(nations view-1 view-2 view-3 view-4 economy core action_combat weapons save_compat tts_budget knowledge_battle jobskills resident_life resident_sim story_links economy_sim naval_sim)
if [[ "$qa_scope" == scene || "$qa_scope" == asset_metadata ]]; then
  cases=(economy core action_combat weapons save_compat tts_budget knowledge_battle jobskills resident_life resident_sim story_links economy_sim naval_sim)
  echo "MARE_QA_DEFERRED=NATIONS_AND_VIEW_SHARDS:FULL_MAIN_OR_RELEASE"
fi
workers="$(nproc 2>/dev/null || printf '2\n')"
if [[ ! "$workers" =~ ^[1-9][0-9]*$ ]]; then workers=2; fi
if (( workers > 7 )); then workers=7; fi
echo "MARE_LOGIC_WORKERS=$workers"
pids=()
declare -A seen_cases=()
for name in "${cases[@]}"; do
  if [[ -n "${seen_cases[$name]:-}" ]]; then echo "MARE_DUPLICATE_LOGIC_CASE=$name" >&2; exit 1; fi
  seen_cases[$name]=1
done
infra_failed=0
for name in "${cases[@]}"; do
  if (( ${#pids[@]} >= workers )); then
    finished=''
    if wait -n -p finished "${pids[@]}"; then
      :
    elif [[ -n "${finished:-}" ]]; then
      infra_failed=1
    fi
    # 아주 짧은 작업이 wait 전에 끝났거나 wait -p 미지원이면 기존 PID를 직접 회수한다.
    if [[ -z "${finished:-}" ]]; then
      finished="${pids[0]}"
      wait "$finished" || infra_failed=1
    fi
    remaining=()
    for pid in "${pids[@]}"; do
      if [[ "$pid" != "$finished" ]]; then remaining+=("$pid"); fi
    done
    pids=("${remaining[@]}")
  fi
  (trap - EXIT; run_logic_case "$name" first) &
  pids+=("$!")
done
for pid in "${pids[@]}"; do wait "$pid" || infra_failed=1; done

# 한 번에 하나만 재검사해 과부하를 줄인다. 전체 추가 실행은 최대 20분 예산으로 제한한다.
# 예산이 부족하거나 기록이 없으면 실패 상태를 유지하며 통과로 간주하지 않는다.
retry_started=$SECONDS
final_failed=$infra_failed
for name in "${cases[@]}"; do
  first="$LOG_DIR/$name.first.status"
  if [[ ! -s "$first" ]]; then
    echo "MARE_CASE_MISSING=$name" >&2
    final_failed=1
    continue
  fi
  cat "$first" >> "$LOG_DIR/summary.tsv"
  IFS=$'\t' read -r recorded attempt status elapsed < "$first"
  if [[ "$recorded" != "$name" || "$attempt" != first || ! "$status" =~ ^[0-9]+$ ]]; then
    final_failed=1
    continue
  fi
  if (( status == 0 )); then continue; fi
  # 실제 실패·입출력 오류는 그대로 차단하고 시간 초과만 재실행한다.
  if (( status != 124 )) || [[ ! -f "$LOG_DIR/$name.first.log" ]] ||
     grep -Eq 'FAIL:|[Aa]ssertion failed|stacktrace:' "$LOG_DIR/$name.first.log"; then
    echo "MARE_CASE_UNRESOLVED=$name FIRST=$status NO_RETRY" >&2
    final_failed=1
    continue
  fi
  touch "$LOG_DIR/had-retry"
  if (( SECONDS - retry_started > 600 )); then
    echo "MARE_RETRY_BUDGET_EXHAUSTED=$name" >&2
    final_failed=1
    continue
  fi
  echo "MARE_RETRY_FAILED_CASE=$name ORIGINAL_EXIT=$status"
  if ! run_logic_case "$name" retry; then final_failed=1; continue; fi
  retry="$LOG_DIR/$name.retry.status"
  cat "$retry" >> "$LOG_DIR/summary.tsv"
  IFS=$'\t' read -r retry_name retry_attempt retry_status retry_elapsed < "$retry"
  if [[ "$retry_name" == "$name" && "$retry_attempt" == retry && "$retry_status" == 0 && "$status" == 124 ]] &&
      ! grep -Eq 'FAIL:|[Aa]ssertion failed|stacktrace:' "$LOG_DIR/$name.first.log"; then
    echo "MARE_TIMEOUT_RECOVERED=$name"
  else
    echo "MARE_CASE_UNRESOLVED=$name FIRST=$status RETRY=$retry_status" >&2
    final_failed=1
  fi
done
echo "MARE_LOGIC_PARALLEL_SECONDS=$((SECONDS - logic_started)) CASES=${#cases[@]} FINAL_EXIT=$final_failed"
if (( final_failed != 0 )); then exit 1; fi

echo "== 문화권 표 검사 =="
{ cat "$ROOT/tests/cultures_stub.luau"; sed "1d" "$ROOT"/src/ReplicatedStorage/Shared/PortCultures.luau; } > "$TMP/Shared/PortCultures.luau"
(cd "$TMP" && "$LUAU" cultures.test.luau)

if [[ "$qa_scope" == scene ]] && ! grep -Fxq -e roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau -e roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau "$scope_file"; then
  echo "MARE_QA_DEFERRED=UNCHANGED_PORT_SMOKE:FULL_MAIN_OR_RELEASE"
  exit 0
fi
echo "== 항구 스모크 빌드 =="
SM="$TMP/smoke"; mkdir -p "$SM"
cp "$ROOT"/src/ReplicatedStorage/Shared/{Ports,AssetIds,PortBuildings,PortBuildingFinish,PortFacilityFacade,OfficialAdvancedRig,Voyage,Ships,ProductionChains,ResidentLife,CityInvestmentPresentation}.luau "$SM/"
{ cat "$ROOT/tests/smoke_prelude.luau"; sed 1d "$ROOT"/src/ReplicatedStorage/Shared/PortIdentity.luau; } > "$SM/PortIdentity.luau"
sed -i -E 's/require\(script\.Parent\.([A-Za-z0-9]+)\)/require(".\/\1")/g' "$SM"/Ports.luau
cp "$ROOT"/tests/mockstate.luau "$ROOT"/tests/smoke_portscene.luau "$SM/"
{ cat "$ROOT/tests/smoke_prelude.luau"; sed 1d "$ROOT"/src/ReplicatedStorage/Shared/PortCultures.luau; } > "$SM/PortCultures.luau"
# [항구 품질 검사] 주민 아바타 생성은 기존 엔진 목업을 유지하고 품질 판단은 실제 Pose 원본을 실행한다.
# 검사기 내부에 품질 단계나 임계값을 다시 구현하지 않는다.
python3 - "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" "$SM/Pose.luau" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text(encoding="utf-8")
start = "local mobileDetailFps = "
end = "-- 주민 얼굴은 머리 메시의 원본 데칼을 사용한다."
if source.count(start) != 1 or source.count(end) != 1:
    raise SystemExit("PORT_SMOKE_POSE_SOURCE_BOUNDARY_INVALID")
left, right = source.index(start), source.index(end)
if left >= right:
    raise SystemExit("PORT_SMOKE_POSE_SOURCE_ORDER_INVALID")
quality = source[left:right]
# PortScene also uses the production shoe-country resolver. Its port catalogue
# already exists in the smoke workspace; only rewrite the Roblox module locator.
shoe_start = source.index("function Pose.residentExactShoeNation(")
shoe_end = source.index("\nend", shoe_start) + len("\nend")
shoe_nation = source[shoe_start:shoe_end].replace('require(script.Parent.Ports)', 'require("./Ports")')
for name in ("nextVisualTier", "visualTier", "visualScale"):
    if quality.count("function Pose." + name + "(") != 1:
        raise SystemExit("PORT_SMOKE_POSE_CONTRACT_MISSING:" + name)
# Roblox 서비스의 입력/렌더 이벤트만 모의한다. 판단·표본 누적 코드는 원본 그대로다.
prefix = """local State = require("./mockstate")
local Pose = { createR15 = function() return nil end }
local UserInputService = { TouchEnabled = true }
local game = { GetService = function(_, name)
    assert(name == "RunService", "PORT_SMOKE_UNKNOWN_POSE_SERVICE:" .. name)
    return {
        IsClient = function() return true end,
        RenderStepped = { Connect = function(_, callback)
            assert(type(callback) == "function" and not State.poseRenderStep)
            State.poseRenderStep = callback
        end },
    }
end }
"""
Path(sys.argv[2]).write_text(prefix + quality + "\n" + shoe_nation + "\nreturn Pose\n", encoding="utf-8")
PY
{ cat "$ROOT/tests/smoke_prelude.luau"; sed -E 's/require\(script\.Parent:WaitForChild\("([A-Za-z0-9]+)"\)\)/require(".\/\1")/g' "$ROOT"/src/ReplicatedStorage/Shared/PortScene.luau; } > "$SM/PortScene.luau"
(cd "$SM" && "$LUAU" smoke_portscene.luau)
 "$scope_file" &&
     ! grep -Evq '^roblox-games/mare-essentia/(assets/inbox-hold/Animals/[a-zA-Z0-9_-]+\.glb(\.license\.json)?|docs/ASSET_MANAGEMENT\.md)
  # 등록 회귀·색상·저장·타입·전투·주민·항구 스모크 검사는 유지한다.
  if [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/assets-wanted.json ]]; then
    qa_scope=asset_metadata
  elif [[ "$(LC_ALL=C sort "$scope_file")" == $'.github/workflows/owner-mare-essentia-assets.yml\nqa/vibe-engine-v8.test.mjs\nroblox-games/mare-essentia/assets/inbox-hold/People/resident-trial-review.json' ]]; then
    qa_scope=asset_metadata
  fi
fi
# [비공개 복장 제작] 실제 게임/등록/공용 학습 코드가 불변인 정확한 가공기 단독 수정.
# 변경 범위가 불명확하거나 삭제·신규·혼합 변경이면 원래 검사 범위를 유지한다.
if [[ -n "$scope_file" && -s "$scope_file" ]] &&
   [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/docs/production/rouen-wardrobe-v1/fit.py ]] &&
   [[ "${GITHUB_EVENT_NAME:-}" == pull_request || "${GITHUB_EVENT_NAME:-}" == push ]] &&
   [[ -n "${GITHUB_EVENT_PATH:-}" && -f "$GITHUB_EVENT_PATH" ]] &&
   python3 - "$ROOT" <<'PY'
import json, os, pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
file = 'roblox-games/mare-essentia/docs/production/rouen-wardrobe-v1/fit.py'
def git(*args):
    return subprocess.check_output(['git', '-C', str(root), *args], stderr=subprocess.DEVNULL).decode().strip()
try:
    event = json.loads(pathlib.Path(os.environ['GITHUB_EVENT_PATH']).read_text(encoding='utf-8'))
    if os.environ['GITHUB_EVENT_NAME'] == 'pull_request':
        pr = event['pull_request']
        base, head = pr['base']['sha'], pr['head']['sha']
        if pr['base']['ref'] != 'main' or not all(re.fullmatch(r'[0-9a-f]{40}', x) for x in (base, head)):
            raise ValueError('unknown PR scope')
        if git('rev-parse', 'HEAD^1') != base or git('rev-parse', 'HEAD^2') != head:
            raise ValueError('unverified merge parents')
    else:
        base, head = event['before'], event['after']
        if event['ref'] != 'refs/heads/main' or not all(re.fullmatch(r'[0-9a-f]{40}', x) for x in (base, head)):
            raise ValueError('unknown push scope')
        if git('rev-parse', 'HEAD') != head or git('rev-parse', 'HEAD^1') != base:
            raise ValueError('unverified push parents')
    if git('diff', '--no-ext-diff', '--no-renames', '--name-status', base, 'HEAD', '--') != 'M\t' + file:
        raise ValueError('not private wardrobe authoring only')
except (KeyError, OSError, ValueError, TypeError, subprocess.CalledProcessError):
    sys.exit(1)
PY
then
  qa_scope=wardrobe_authoring
fi
if [[ "${1:-}" == scope ]]; then printf '%s\n' "$qa_scope"; exit 0; fi

# 기존 로직 검사 단계에서 가공기 구문만 확인한다. 실제 가공·보안·권리·착용 검증은 기존 책임 실행기가 유지한다.
if [[ "$qa_scope" == wardrobe_authoring && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  python3 - "$ROOT/docs/production/rouen-wardrobe-v1/fit.py" <<'PY'
import ast, pathlib, sys
ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8'))
PY
  echo "MARE_DEVELOPMENT_QA_SCOPE=wardrobe_authoring"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_CODE_AND_ASSETS"
  exit 0
fi

# 문서만 변경된 정확한 PR은 기존 보안/전체 공통 검사에 맡기고 Luau 시뮬레이션을 반복하지 않는다.
if [[ "$qa_scope" == art_docs && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  echo "MARE_DEVELOPMENT_QA_SCOPE=art_docs"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_CODE_AND_ASSETS"
  exit 0
fi

if [[ "$qa_scope" == encyclopedia_content && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  python3 - "$ROOT" <<'PY'
import ast, json, pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
script = root / "tools/encyclopedia-wiki-bake.py"
ast.parse(script.read_text(encoding="utf-8"))
def unique(pairs):
    result = {}
    for key, title in pairs:
        if key in result or not re.fullmatch(r"[a-z][a-z0-9_]*", key):
            raise ValueError("invalid or duplicate encyclopedia card ID: " + key)
        if not isinstance(title, str) or not title.strip() or len(title) > 160 or re.search(r"[\x00-\x1f|#<>]", title):
            raise ValueError("invalid encyclopedia title: " + key)
        result[key] = title
    return result
mapping = json.loads((root / "tools/encyclopedia-wiki-sources.json").read_text(encoding="utf-8"), object_pairs_hook=unique)
catalog = json.loads(subprocess.check_output([sys.executable, str(script), "--catalog-report"], encoding="utf-8"))
knowledge = (root / "src/ReplicatedStorage/Shared/KnowledgeCards.luau").read_text(encoding="utf-8")
known = set(re.findall(r'^\s*\{\s*"([a-z][a-z0-9_]*)",\s*"[^"]+",\s*"[A-Za-z]+"', knowledge.split("\nlocal Articles:", 1)[0], re.M))
fiction = {card["id"] for card in catalog["game_fiction"]}
invalid = mapping.keys() - known | mapping.keys() & fiction
if invalid or not catalog["total"]:
    raise ValueError("invalid encyclopedia source keys: " + ", ".join(sorted(invalid)))
print("MARE_ENCYCLOPEDIA_SOURCE_CONTRACT=PASS")
PY
  echo "MARE_DEVELOPMENT_QA_SCOPE=encyclopedia_content"
  exit 0
fi

# 등록 도구 변경은 기존 Vibe QA의 JavaScript 구문·등록기 회귀와 보안 검사 대상이다.
# 이 실행기는 기존 자산 장부 검사만 수행하며 변경되지 않은 Luau 게임 로직은 실행하지 않는다.
if [[ "$qa_scope" == asset_registration && "${1:-}" == "" ]]; then
  echo "MARE_DEVELOPMENT_QA_SCOPE=asset_registration"
  echo "== 에셋 등록 검사 =="
  python3 "$ROOT/tools/devloop/asset_check.py" "$ROOT"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_LOGIC"
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/Shared" "$TMP/Services"
cp "$ROOT"/src/ReplicatedStorage/Shared/*.luau "$TMP/Shared/"
cp "$ROOT"/src/ServerScriptService/Services/*.luau "$TMP/Services/"
cp "$ROOT"/tests/*.luau "$TMP/"
# Roblox 엔진 전용 장면과 카드 UI는 CLI 타입 검사 대상에서 제외한다.
rm -f "$TMP"/Shared/PortScene.luau "$TMP"/Shared/VoyageScene.luau "$TMP"/Shared/FieldScene.luau "$TMP"/Shared/CommonVFX.luau "$TMP"/Shared/CommonMotion.luau "$TMP"/Shared/FieldMotion.luau "$TMP"/Shared/FieldMonsterVisual.luau "$TMP"/Shared/Pose.luau "$TMP"/Shared/Flags.luau "$TMP"/Shared/NavalBattle.luau "$TMP"/Shared/Sfx.luau "$TMP"/Shared/CardGallery.luau "$TMP"/Shared/DeckBuilder.luau "$TMP"/Shared/PortCultures.luau "$TMP"/Shared/CardSymbols.luau "$TMP"/Shared/CardTheme.luau "$TMP"/Shared/DiscoveryStage.luau "$TMP"/Shared/PlacementOverrides.luau "$TMP"/Shared/BattleButtonFx.luau "$TMP"/Shared/DevChecks.luau

sed -i -E 's/require\(script\.Parent\.([A-Za-z0-9]+)\)/require(".\/\1")/g' "$TMP"/Shared/*.luau "$TMP"/Services/*.luau

if [ "${1:-}" = "balance" ]; then
  (cd "$TMP" && "$LUAU" balance.luau)
  exit 0
fi

if [ "${1:-}" = "quality" ]; then
  (cd "$TMP" && "$LUAU" gen_quality.luau)
  exit 0
fi

if [ "${1:-}" = "catalog" ]; then
  (cd "$TMP" && "$LUAU" gen_catalog.luau)
  exit 0
fi

echo "MARE_DEVELOPMENT_QA_SCOPE=$qa_scope"
echo "MARE_DEVELOPMENT_QA_REQUIRED=SYNTAX,TYPE,CHANGED_FEATURE,DUPLICATE"

# [촬영 명령 선검사] 실제 Studio 슬롯을 사용하기 전에 변경된 촬영 명령의 Luau 구문을 검사한다.
# 전체 검증(변경 범위 불명)에서는 정본 자동검수 스크립트를 확인한다. 동일 코드만 한 번 컴파일한다.
COMPILE="${LUAU_DIR:+$LUAU_DIR/}luau-compile"
if ! command -v "$COMPILE" >/dev/null 2>&1 && [ ! -x "$COMPILE" ]; then
  echo "MARE_SYNTAX_COMPILER_MISSING" >&2; exit 1
fi
python3 - "$ROOT" "$COMPILE" "$scope_file" <<'PY'
import concurrent.futures, json, os, pathlib, subprocess, sys, tempfile
root = pathlib.Path(sys.argv[1])
compiler = sys.argv[2]
scope = pathlib.Path(sys.argv[3]) if sys.argv[3] else None
prefix = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/'
if scope and scope.is_file() and scope.stat().st_size:
    scripts = [root / 'tools/devloop/studio-scripts' / pathlib.Path(p).name
               for p in scope.read_text(encoding='utf-8').splitlines()
               if p.startswith(prefix) and p.endswith('.json') and not pathlib.Path(p).name.startswith('_')]
    scripts = [p for p in scripts if p.is_file()]
    if 'roblox-games/mare-essentia/tests/run.sh' in scope.read_text(encoding='utf-8').splitlines():
        scripts.append(root / 'tools/devloop/studio-scripts/mare-qa-click.json')
else:
    scripts = [root / 'tools/devloop/studio-scripts/mare-qa-click.json']
commands = {}
for script in sorted(set(scripts)):
    steps = json.loads(script.read_text(encoding='utf-8'))
    if not isinstance(steps, list):
        raise SystemExit(f'MARE_STUDIO_SCRIPT_INVALID={script.name}')
    for i, step in enumerate(steps):
        if step.get('type') in ('luau', 'click_from_luau'):
            code = step.get('code')
            if not isinstance(code, str) or not code.strip():
                raise SystemExit(f'MARE_STUDIO_COMMAND_INVALID={script.name}:{i}')
            commands.setdefault(code, []).append(f'{script.name}:{i}')
if commands:
    with tempfile.TemporaryDirectory() as temp:
        def check(item):
            i, (code, locations) = item
            file = pathlib.Path(temp) / f'{i}.luau'
            file.write_text(code, encoding='utf-8')
            result = subprocess.run([compiler, '--null', str(file)], capture_output=True, text=True)
            return locations, result.returncode, result.stderr or result.stdout
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
            failures = [(loc, msg) for loc, status, msg in pool.map(check, enumerate(commands.items())) if status]
        for locations, message in failures:
            print(f'MARE_STUDIO_COMMAND_SYNTAX_FAIL={",".join(locations)}: {message.strip()}', file=sys.stderr)
        if failures:
            raise SystemExit(1)
    print(f'MARE_STUDIO_COMMAND_SYNTAX_PASS=unique:{len(commands)} total:{sum(map(len, commands.values()))}')
else:
    print('MARE_STUDIO_COMMAND_SYNTAX=NO_CHANGED_SCRIPT')
PY

echo "== 린트(반복 실수 패턴) =="
LINT="$ROOT/../../tools/devloop/lint_luau.py"
bash "$ROOT/tests/lint_selftest.sh" "$LINT"
python3 "$LINT" "$ROOT"
if git -C "$ROOT" rev-parse --verify -q origin/main >/dev/null 2>&1; then
  python3 "$LINT" "$ROOT" --diff origin/main || echo "경고: 변경분 린트 위반(기본 도형·디버그 출력 추가) — 검토 필요"
fi

echo "== 에셋 등록 검사 =="
python3 "$ROOT/tools/devloop/asset_check.py" "$ROOT"

# [런던 등록 회귀] 등록기·자산 변경과 전체 검증에서는 기존 등록기를 그대로 검증한다.
if [[ "$qa_scope" != scene ]]; then
echo "== 런던 GLB 등록 검사 회귀 =="
python3 - "$ROOT/../../tools/devloop/register_asset.py" <<'PY'
import hashlib, json, pathlib, struct, subprocess, sys, tempfile
registrar = pathlib.Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as tmp:
    base = pathlib.Path(tmp)
    root = base / "mare-essentia"
    inbox = root / "assets/inbox/Town"
    town = root / "assets/town"
    inbox.mkdir(parents=True)
    town.mkdir()
    policy = base / "company-learning"
    policy.mkdir()
    (policy / "platform-release-roadmap.json").write_text(json.dumps({
        "livingMotionVisualQualityContract": {"assetAdaptation": {"contentSafety": {"blockedAssets": []}}}
    }))
    original = town / "original.glb"
    original.write_bytes(b"original-source-fixture")
    source = str(original)
    digest = lambda b: hashlib.sha256(b).hexdigest()
    blob = lambda b: hashlib.sha1(("blob %d\0" % len(b)).encode() + b).hexdigest()
    (root / "assets-registered.json").write_text(json.dumps({"assets": {
        "Town/original": {"source": source, "license": "CC0-1.0", "usePermissionGranted": True}
    }}))
    (root / "assets/SOURCES.md").touch()
    model = inbox / "london_test.glb"
    proof = model.with_suffix(".glb.license.json")
    def make_model(count=3):
        document = {"nodes": [{"mesh": 0}], "meshes": [{"primitives": [{"indices": 0}]}],
                    "accessors": [{"count": count}]}
        chunk = json.dumps(document).encode()
        chunk += b" " * (-len(chunk) % 4)
        binary = struct.pack("<II", 4, 0x004e4942) + b"\0" * 4
        return struct.pack("<4sIIII", b"glTF", 2, 20 + len(chunk) + len(binary), len(chunk), 0x4e4f534a) + chunk + binary
    data = make_model()
    model.write_bytes(data)
    meta = {"license": "CC0-1.0", "author": "fixture", "source": "https://example.com/source",
            "sha256": digest(data), "bytes": len(data), "triangles": 1, "derived": True,
            "modification": "fixture", "originalFiles": [{"repositoryPath": source,
            "license": "CC0-1.0", "originalUrl": "https://example.com/source",
            "sha256": digest(original.read_bytes()), "gitBlobSha1": blob(original.read_bytes())}]}
    def run(expected, marker=None, dry=True, partial=False):
        args = [sys.executable, "-O", str(registrar), str(root), "--kind=Town", "--prefix=london_"]
        if dry: args.append("--dry-run")
        if partial: args.append("--allow-partial")
        result = subprocess.run(args, cwd=base, capture_output=True, text=True)
        if result.returncode != expected or (marker and marker not in result.stdout):
            raise SystemExit("MARE_LONDON_REGISTRATION_REGRESSION: " + result.stdout + result.stderr)
        if dry and not model.exists():
            raise SystemExit("MARE_LONDON_DRY_RUN_MUTATED_SOURCE")
    proof.write_text(json.dumps(meta))
    run(0)
    proof.write_text(json.dumps(dict(meta, triangles=2)))
    run(1, "ASSET_TRIANGLE_COUNT_MISMATCH")
    proof.write_text("{")
    run(1, "라이선스 증빙 읽기 실패")
    bad = make_model(4)
    model.write_bytes(bad)
    proof.write_text(json.dumps(dict(meta, sha256=digest(bad), bytes=len(bad))))
    run(1, "ASSET_TRIANGLE_LAYOUT_INVALID")
    model.write_bytes(data)
    proof.write_text(json.dumps(dict(meta, sha256="0" * 64)))
    run(1, "ASSET_BINARY_HASH_OR_SIZE_MISMATCH")
    proof.write_text(json.dumps(meta))
    duplicate = town / "duplicate.glb"
    duplicate.write_bytes(data)
    run(1, "중복")
    duplicate.unlink()
    # 한 건이 실패해도 합격 원본만 이동하고 거부 원본·증빙은 그대로 둔다.
    rejected = inbox / "london_rejected.glb"
    rejected_data = make_model(6)
    rejected.write_bytes(rejected_data)
    rejected_proof = rejected.with_suffix(".glb.license.json")
    rejected_meta = dict(meta, sha256=digest(rejected_data), bytes=len(rejected_data), triangles=3)
    rejected_proof.write_text(json.dumps(rejected_meta))
    run(1, "ASSET_TRIANGLE_COUNT_MISMATCH", dry=False)
    if not model.exists(): raise SystemExit("MARE_LONDON_STRICT_GATE_MUTATED_SOURCE")
    run(0, "MARE_LONDON_STAGING_PARTIAL: ready=1 rejected=1", dry=False, partial=True)
    if rejected.read_bytes() != rejected_data or json.loads(rejected_proof.read_text()) != rejected_meta or (town / rejected.name).exists():
        raise SystemExit("MARE_LONDON_REJECTED_SOURCE_NOT_PRESERVED")
    if (root / "assets/SOURCES.md").read_text():
        raise SystemExit("MARE_LONDON_UNREGISTERED_SOURCE_LEDGER_WRITE")
    if model.exists() or proof.exists() or (town / model.name).read_bytes() != data or not (town / proof.name).exists():
        raise SystemExit("MARE_LONDON_VALIDATED_SOURCE_NOT_STAGED")
    # 기존 런던 회귀에 전체 항구의 실제 입고 선별과 부분 성공을 추가한다.
    docs = root / "docs"
    (docs / "ports").mkdir(parents=True)
    # Keep the synthetic registrar root aligned with the exact Town scope inputs.
    (docs / "residents").mkdir()
    (docs / "residents/OUTFIT_SPEC.md").write_text("| iberia | test culture |\n", encoding="utf-8")
    (docs / "ports/CULTURE_SET.md").write_text("| `bld_well` | test Town slot |\n", encoding="utf-8")
    (docs / "port_asset_prompts.csv").write_text(
        "port_id,port,asset_id\namsterdam,Amsterdam,amsterdam_house_2\n", encoding="utf-8")
    (docs / "ports/amsterdam.md").write_text(
        "#### `amsterdam_bank_1` — bank\n#### `amsterdam_guild_1` — guild\n#### `amsterdam_workers` — workers\n",
        encoding="utf-8")
    def port_fixture(name, count, recorded=None):
        target = inbox / (name + ".glb")
        binary = make_model(count)
        target.write_bytes(binary)
        target.with_suffix(".glb.license.json").write_text(json.dumps(dict(meta,
            sha256=digest(binary), bytes=len(binary), triangles=count // 3 if recorded is None else recorded)))
        return target
    valid = [port_fixture("amsterdam_house_2", 9), port_fixture("amsterdam_bank_1", 12)]
    wrong = port_fixture("amsterdam_guild_1", 15, 99)
    excluded = [port_fixture("amsterdam_workers", 18), port_fixture("amsterdam_unknown_test", 21)]
    args = [sys.executable, "-O", str(registrar), str(root), "--kind=Town", "--port-assets"]
    result = subprocess.run(args + ["--dry-run"], cwd=base, capture_output=True, text=True)
    if result.returncode != 1 or "ASSET_TRIANGLE_COUNT_MISMATCH" not in result.stdout or not all(x.exists() for x in valid + [wrong] + excluded):
        raise SystemExit("MARE_PORT_STRICT_REGRESSION: " + result.stdout + result.stderr)
    result = subprocess.run(args + ["--allow-partial"], cwd=base, capture_output=True, text=True)
    if result.returncode != 0 or "MARE_PORT_STAGING_PARTIAL: ready=2 rejected=2" not in result.stdout:
        raise SystemExit("MARE_PORT_PARTIAL_REGRESSION: " + result.stdout + result.stderr)
    for model in valid:
        if model.exists() or model.with_suffix(".glb.license.json").exists() or not (town / model.name).is_file() or not (town / (model.name + ".license.json")).is_file():
            raise SystemExit("MARE_PORT_VALID_SOURCE_NOT_STAGED:" + model.name)
    for model in [wrong] + excluded:
        if not model.is_file() or not model.with_suffix(".glb.license.json").is_file() or (town / model.name).exists():
            raise SystemExit("MARE_PORT_REJECTED_OR_OUT_OF_SCOPE_MUTATED:" + model.name)
    if (root / "assets/SOURCES.md").read_text():
        raise SystemExit("MARE_PORT_UNREGISTERED_SOURCE_LEDGER_WRITE")
print("MARE_PORT_REGISTRATION_REGRESSION=PASS")
print("MARE_LONDON_REGISTRATION_REGRESSION=PASS")
PY
else
  echo "MARE_QA_DEFERRED=UNRELATED_REGISTRATION_FIXTURE:FULL_MAIN_OR_RELEASE"
fi

# [전투 화면 회귀] Roblox 전용 3D 장면은 엔진 실행 대신 원본 Luau 문법을 컴파일 검증한다.
# 원래 클라이언트 검사·병합 충돌 검사 유지, 새 우회 실행기 없이 기존 테스트에서 직접 확인.
if grep -n '^<<<<<<<\|^>>>>>>>' "$ROOT"/src/StarterPlayer/*.luau "$ROOT"/src/ReplicatedStorage/Shared/*.luau "$ROOT"/src/ServerScriptService/*.luau "$ROOT"/src/ServerScriptService/Services/*.luau; then
  echo "병합 충돌 표식이 남아 있어요"; exit 1
fi
if command -v "$COMPILE" >/dev/null 2>&1 || [ -x "$COMPILE" ]; then
  echo "== 클라이언트·전투 장면 컴파일 검사 =="
  "$COMPILE" --null "$ROOT/src/StarterPlayer/Game.client.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/FieldScene.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/PortScene.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/CardSymbols.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/CardTheme.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/VoyageScene.luau" >/dev/null
  # 장면 전용 검사에는 위의 기존 책임 파일만 컴파일한다. 전체 모드에서 다른 원본도 검증한다.
  if [[ "$qa_scope" != scene ]]; then
  while IFS= read -r -d '' source; do
    case "$source" in
      "$ROOT/src/StarterPlayer/Game.client.luau"|"$ROOT/src/ReplicatedStorage/Shared/FieldScene.luau"|"$ROOT/src/ReplicatedStorage/Shared/PortScene.luau"|"$ROOT/src/ReplicatedStorage/Shared/Pose.luau"|"$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau"|"$ROOT/src/ReplicatedStorage/Shared/CardSymbols.luau"|"$ROOT/src/ReplicatedStorage/Shared/CardTheme.luau"|"$ROOT/src/ReplicatedStorage/Shared/VoyageScene.luau") continue;;
    esac
    "$COMPILE" --null "$source" >/dev/null
  done < <(find "$ROOT/src" -type f -name '*.luau' -print0)
  fi
else
  echo "MARE_SYNTAX_COMPILER_MISSING" >&2; exit 1
fi

echo "== 해전 보상 장부 통합 회귀 검사 =="
python3 - "$ROOT/src/StarterPlayer/Game.client.luau" "$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau" <<'PY'
from pathlib import Path
import sys
client, naval = (Path(p).read_text(encoding="utf-8") for p in sys.argv[1:])
assert 'sheet.Name = "NavalSettlement"' not in naval, "MARE_DUPLICATE_NAVAL_REWARD_UI"
assert 'local receipts = opts.onSettle()' in naval and 'opts.onDone(math.floor(flair), replay == true)' in naval, "MARE_NAVAL_SETTLEMENT_CALLBACK"
assert 'action == "ResolveBattle" and result.ok and view.lastBattle and view.lastBattle.pending == false' in client, "MARE_NAVAL_REWARD_UNVERIFIED_RESPONSE"
assert 'H.checkQuestResults(naval, result.message, rewardPick)' in client and 'bossReward.naval = report' in client, "MARE_NAVAL_REWARD_QUEUE_BINDING"
assert 'fresh[1].rewardPick = rewardPick' in client and 'pickBox.Name = "QuestRewardCardPick"' in client, "MARE_NAVAL_REWARD_PICK_LEDGER"
assert 'H.call("CardPick", { index = index })' in client and 'table.concat(pending, ",") ~= pickKey' in client, "MARE_NAVAL_REWARD_PICK_SERVER"
assert 'H.deckPickShown' not in client, "MARE_NAVAL_DUPLICATE_DECK_POPUP"
assert 'd.naval.coinsDelta' in client and 'd.naval.fameDelta' in client and 'report.hullBefore, report.hullAfter, report.crewBefore, report.crewAfter' in client, "MARE_NAVAL_REWARD_METRICS"
assert 'while player.Parent and H.questResultQueueRunning and not inField and currentTab == returnTab and main.Visible do' in client, "MARE_NAVAL_REWARD_NEXT_WAVE_GUARD"
PY

echo "== 항해 중 항구 3D 연출 중단 회귀 검사 =="
python3 - "$ROOT/src/ReplicatedStorage/Shared/PortScene.luau" <<'PY'
from pathlib import Path
import sys
source = Path(sys.argv[1]).read_text(encoding="utf-8")
walk = source.index('local walkConn = RunService.PreSimulation:Connect(function(deltaTime)')
ship = source.index('local conn = RunService.Heartbeat:Connect(function()', walk)
walker_block = source[walk:source.index('local now = os.clock()', walk)]
ship_block = source[ship:source.index('local t = os.clock() - t0', ship)]
if 'if not folder.Parent or workspace:GetAttribute("VoyageActive") then return end' not in walker_block:
    raise SystemExit("MARE_PORT_OFFSCREEN_NPC_GUARD_MISSING")
if 'if not folder.Parent then return end' not in ship_block:
    raise SystemExit("MARE_PORT_DESTROYED_VISUAL_GUARD_MISSING")
if 'if workspace:GetAttribute("VoyageActive") then\n\t\t\tif not wasVoyageActive then\n\t\t\t\tsetFoam(0)\n\t\t\t\twasVoyageActive = true\n\t\t\tend\n\t\t\treturn\n\t\tend' not in ship_block:
    raise SystemExit("MARE_PORT_OFFSCREEN_SHIP_WAKE_NOT_STOPPED")
if 'wasVoyageActive = false' not in source:
    raise SystemExit("MARE_PORT_WAKE_MUST_RESET_AFTER_VOYAGE")
if 'folder.Destroying:Connect(function()\n\t\twalkConn:Disconnect()' not in source:
    raise SystemExit("MARE_PORT_NPC_CONNECTION_CLEANUP_MISSING")
if 'folder.Destroying:Connect(function()\n\t\tconn:Disconnect()' not in source:
    raise SystemExit("MARE_PORT_SHIP_CONNECTION_CLEANUP_MISSING")
# [항구 조명] 원래 주야 변화와 창문 조명은 유지하되 파괴/이탈된 조명 참조만 제거한다.
climate = source.index('local climateConn = RunService.Heartbeat:Connect(function()')
window = source[climate:source.index('if snow then', source.index('if rays then rays.Intensity', climate))]
if 'for index = #lights, 1, -1 do' not in window:
    raise SystemExit("MARE_PORT_REMOVED_LIGHT_PRUNE_LOOP_MISSING")
if 'if not entry.light:IsDescendantOf(folder) then\n\t\t\t\ttable.remove(lights, index)' not in window:
    raise SystemExit("MARE_PORT_REMOVED_LIGHT_REFERENCE_NOT_RELEASED")
if 'entry.light.Brightness = entry.brightness * (0.16 + 2.15 * night)' not in window:
    raise SystemExit("MARE_PORT_DAY_NIGHT_LIGHT_CYCLE_CHANGED")
if 'window.Transparency = math.clamp(0.92 - night * 0.78, 0.14, 0.92)' not in window:
    raise SystemExit("MARE_PORT_WINDOW_NIGHT_GLOW_CHANGED")
# [승인된 모델] 원래 Loader에서 실측 3축 크기·NaN·무한값을 감사하고 원본 모델은 교체하지 않는다.
root = Path(sys.argv[1]).parents[3]
loader = (root / "src/ServerScriptService/AssetLoader.server.luau").read_text(encoding="utf-8")
if 'pcall(model.GetBoundingBox, model)' not in loader:
    raise SystemExit("MARE_MODEL_REAL_BOUNDS_AUDIT_MISSING")
if 'bounds.X > 0.0001 and bounds.Y > 0.0001 and bounds.Z > 0.0001' not in loader:
    raise SystemExit("MARE_MODEL_EMPTY_GEOMETRY_CHECK_MISSING")
if 'bounds.X < math.huge and bounds.Y < math.huge and bounds.Z < math.huge' not in loader:
    raise SystemExit("MARE_MODEL_INVALID_GEOMETRY_CHECK_MISSING")
if 'if studioAudit then\n\t\t\t\t\t\tgeometryChecked += 1' not in loader:
    raise SystemExit("MARE_MODEL_AUDIT_MUST_NOT_ALTER_LIVE_GAME")
if 'MareModelGeometryAuditState' not in loader or 'MareModelGeometryAudit' not in loader:
    raise SystemExit("MARE_MODEL_GEOMETRY_AUDIT_RESULT_MISSING")
# [R15 보정] 기존 관절을 중복 생성하지 않으면서 부족한 관절과 180도 뒤집힌 팔을 복구한다.
pose = (root / "src/ReplicatedStorage/Shared/Pose.luau").read_text(encoding="utf-8")
if 'if joints < 15 and humanoid and not hasNativeConstraints then' not in pose:
    raise SystemExit("MARE_R15_INCOMPLETE_JOINT_REPAIR_REQUIRED")
if 'and not p1:FindFirstChild(link[1]) then' not in pose:
    raise SystemExit("MARE_R15_EXISTING_JOINT_MUST_BE_PRESERVED")
if 'if axis.Magnitude < 1e-4 then\n\t\taxis = Vector3.new(1, 0, 0)' not in pose:
    raise SystemExit("MARE_R15_OPPOSITE_ARM_AXIS_REPAIR_REQUIRED")
if 'if angle < 0.15 then' not in pose:
    raise SystemExit("MARE_R15_NEUTRAL_ARM_POSE_MUST_BE_PRESERVED")
print("MARE_PORT_OFFSCREEN_VISUAL_GATE=PASS")
print("MARE_PORT_LIGHT_LIFECYCLE=PASS")
print("MARE_MODEL_GEOMETRY_AND_R15_REPAIR=PASS")
PY

echo "== 기존 장신구 실제 가시 상태 검사 =="
python3 - "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" "$TMP/accessory_visibility.luau" <<'PY'
import pathlib, sys
pose = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
start = pose.index("-- [기존 장신구 실측]")
end = pose.index("-- [검증용 진단]", start)
block = pose[start:end]
# 실제 수염 분류표도 함께 추출하여 독립 실행 시 원본과 동일한 분류를 검증한다.
beard_start = pose.index("local NPC_BEARD_FIT = {")
beard_end = pose.index("local NPC_CULTURE_BEARD = {", beard_start)
beard_fit = pose[beard_start:beard_end]
prelude = '''
-- Use the production headwear visibility rule in this isolated Pose excerpt.
local Pose = {ResidentHeadwear = require("./Shared/ResidentHeadwear")(
    {new = function(x, y, z) return {X = x, Y = y, Z = z} end},
    {fromRGB = function(r, g, b) return {R = r / 255, G = g / 255, B = b / 255} end}
)}
local function slot(name, transparency, localTransparency)
    local part = {Transparency = transparency, LocalTransparencyModifier = localTransparency}
    function part:IsA(kind) return kind == "BasePart" end
    local worn = {Name = name}
    function worn:IsA(kind) return kind == "Model" end
    function worn:GetDescendants() return {part} end
    return worn
end
local function inspect(children, accessory)
    local attrs = {NpcVisibleAccessoryMesh = "stale", NpcExternalAccessorySelected = "stale"}
    local model = {}
    function model:GetChildren() return children end
    function model:SetAttribute(key, value) attrs[key] = value end
    local npcOutfit, accessoryVisible = true, 99
'''
postlude = '''
    return accessoryVisible, attrs.NpcVisibleAccessoryMesh, attrs.NpcExternalAccessorySelected
end
local hat = slot("R15Asset_acc_feather_hat_Head", 0, 0)
local old = slot("R15Asset_cc0_ring_1_RightHand", 0, 1)
local beard = slot("R15Asset_hair_beard_Head", 0, 0)
local hidden = slot("R15Asset_acc_ribbon_bow_Head", 1, 0)
local n, visible, external = inspect({old, hat, beard, hidden}, {"acc_feather_hat", "Head"})
assert(n == 2 and visible == "acc_feather_hat" and external == nil)
n, visible, external = inspect({old, hidden}, {"cc0_ring_1", "RightHand"})
assert(n == 0 and visible == nil and external == nil)
local ring = slot("R15Asset_cc0_ring_1_RightHand", 0, 0)
n, visible, external = inspect({hat, ring}, {"cc0_ring_1", "RightHand"})
assert(n == 2 and visible == "cc0_ring_1" and external == "cc0_ring_1")
n, visible, external = inspect({hat, old}, {"cc0_ring_1", "RightHand"})
assert(n == 1 and visible == "acc_feather_hat" and external == nil)
n, visible, external = inspect({beard}, nil)
assert(n == 1 and visible == nil and external == nil)
for _, name in {"hair_mustache", "hair_goatee", "hair_beard_long", "hair_beard_curly", "hair_beard_split", "hair_beard_coiled"} do
    local variant = slot("R15Asset_" .. name .. "_Head", 0, 0)
    n, visible, external = inspect({variant}, nil)
    assert(n == 1 and visible == nil and external == nil, name)
    n, visible, external = inspect({slot("R15Asset_" .. name .. "_Head", 0, 1)}, nil)
    assert(n == 0 and visible == nil and external == nil, name)
end
print("MARE_EXISTING_ACCESSORY_VISIBILITY=PASS")
'''
pathlib.Path(sys.argv[2]).write_text(beard_fit + prelude + block + postlude, encoding="utf-8")
PY
(cd "$TMP" && "$LUAU" accessory_visibility.luau)

echo "== 무기 연타·아이콘 스킬·저장 회귀 검사 =="
(cd "$ROOT/../.." && node --test qa/mare-essentia-datastore-name.test.mjs)

echo "== 최상위 local 한도(레지스터 200) =="
# 클라이언트 진입 스크립트는 최상위 local 이 200을 넘으면 컴파일 자체가 실패한다(게임 화면이 안 뜸).
# 여유가 3 미만이면 실패: python3 tools/luau_local_budget.py fix <파일> 로 자동 조절하거나 새 변수는 do 블록/H 테이블에.
if command -v "$COMPILE" >/dev/null 2>&1 || [ -x "$COMPILE" ]; then
  LUAU_COMPILE="$(command -v "$COMPILE" || echo "$COMPILE")" python3 "$ROOT/tools/luau_local_budget.py" check "$ROOT/src/StarterPlayer/Game.client.luau" --min 3
fi
echo "== 256색 자산 금지 =="
# 2026-11-24 오너 지시: 256색(팔레트·감색) 원화·UI 자산 등록 금지. 옛 자산은 docs/assets/legacy_256color.txt 교체 대상.
if [[ "${GITHUB_EVENT_NAME:-}" == pull_request && -n "${GITHUB_SHA:-}" &&
      "$(git -C "$ROOT" rev-parse HEAD)" == "$GITHUB_SHA" ]] &&
   git -C "$ROOT" rev-parse --verify 'HEAD^2' >/dev/null 2>&1 &&
   git -C "$ROOT" diff --quiet HEAD^1 HEAD -- \
     ':(top,glob,icase)**/*.png' ':(top,glob,icase)**/*.jpg' ':(top,glob,icase)**/*.jpeg' \
     ':(top)roblox-games/mare-essentia/assets-registered.json' \
     ':(top)roblox-games/mare-essentia/docs/assets/legacy_256color.txt' \
     ':(top)tools/devloop/asset_color_check.py'; then
  echo "MARE_QA_DEFERRED=UNCHANGED_ASSET_COLOR:FULL_MAIN_OR_RELEASE"
elif python3 -c "import PIL" >/dev/null 2>&1; then
  python3 "$ROOT/../../tools/devloop/asset_color_check.py" "$ROOT"
else
  echo "PIL 없음: 256색 검사 건너뜀"
fi
echo "== 타입 검사 =="
"$ANALYZE" "$TMP"/Shared/*.luau "$TMP"/Services/*.luau "$TMP/logic.test.luau" "$TMP/knowledge_battle.test.luau" "$TMP/action_combat.test.luau" "$TMP/economy.test.luau" "$TMP/jobskills.test.luau" "$TMP/weapons.test.luau" "$TMP/resident_life.test.luau" "$TMP/resident_sim.test.luau" "$TMP/save_compat.test.luau" "$TMP/save_fixtures.luau" "$TMP/story_links.test.luau" "$TMP/economy_sim.luau" "$TMP/tts_budget.test.luau" "$TMP/naval_sim.luau"
echo "OK"

# 독립 검사 18개를 CPU 수에 맞춘 최대 7개 슬롯에서 실행한다. 동일 소스에서 성공한 검사는 반복하지 않는다.
# 실제 CI 8분할 405초 대비 기존 4분할 294초: 추가 분할에 따른 중복 초기화 비용을 피한다.
# 시간 초과만 재검사 성공으로 복구할 수 있다. 실제 단언 실패는 재검사 결과와 무관하게 차단한다.
# 해도 표시만 바뀐 PR: 앞의 문법·타입·등록·저장 관련 정적 회귀는 유지하고
# 기존 메뉴/해도 회귀를 실행한다. 게임 전체 시뮬레이션은 main 및 출시에서 유지.
if [[ "$qa_scope" == map_ui ]]; then
  (cd "$ROOT/../.." && node --test qa/mare-flow-story-menu.test.mjs)
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_SIMULATION:FULL_MAIN_OR_RELEASE"
  exit 0
fi
echo "== 독립 로직 테스트 동적 병렬 검사 =="
logic_started=$SECONDS
LOG_DIR="${MARE_LOG_DIR:-$TMP/logic-logs}"
mkdir -p "$LOG_DIR"
git -C "$ROOT" rev-parse HEAD > "$LOG_DIR/source.sha"
printf 'case\tattempt\texit\tseconds\n' > "$LOG_DIR/summary.tsv"
# 같은 실행의 직전 회차에서 동일 체크아웃·범위·실행기가 검증된 경우에만 재사용한다.
previous="${MARE_PREVIOUS_LOG_DIR:-}"
run_id="${GITHUB_RUN_ID:-local}"
run_attempt="${GITHUB_RUN_ATTEMPT:-1}"
reuse=0
source_sha="$(cat "$LOG_DIR/source.sha")"
if [[ "${GITHUB_ACTIONS:-}" == true && "$run_id" =~ ^[0-9]+$ && "$run_attempt" =~ ^[1-9][0-9]*$ ]]; then
  luau_sha="$(sha256sum < "$(command -v "$LUAU")")"
  printf '%s\n' "$source_sha" "$run_id" "$run_attempt" "$qa_scope" "$luau_sha" > "$LOG_DIR/identity"
  if (( run_attempt > 1 )) && [[ -n "$previous" && -f "$previous/identity" ]]; then
    expected="$(printf '%s\n' "$source_sha" "$run_id" "$((run_attempt - 1))" "$qa_scope" "$luau_sha")"
    if [[ "$(cat "$previous/identity")" == "$expected" ]]; then reuse=1; fi
  fi
fi

run_logic_case() {
  local name="$1" attempt="$2" started=$SECONDS status
  local -a args
  case "$name" in
    core) args=(logic.test.luau -a core);;
    nations) args=(logic.test.luau -a nations);;
    view-[1-4]) args=(logic.test.luau -a views "${name#view-}" 4);;
    action_combat|weapons|save_compat|tts_budget|knowledge_battle|jobskills|resident_life|resident_sim|story_links|economy)
      args=("$name.test.luau");;
    economy_sim|naval_sim) args=("$name.luau");;
    *) echo "MARE_UNKNOWN_LOGIC_CASE=$name" >&2; return 1;;
  esac
  local log="$LOG_DIR/$name.$attempt.log" result="$LOG_DIR/$name.$attempt.status"
  local proof="$LOG_DIR/$name.$attempt.sha256" prior_name prior_attempt prior_status prior_elapsed digest
  local -a codes
  rm -f "$result" "$proof" "$log" || return 1
  if (( reuse )) && [[ "$attempt" == first && -f "$previous/$name.first.status" && -f "$previous/$name.first.log" && -f "$previous/$name.first.sha256" ]]; then
    if IFS=$'\t' read -r prior_name prior_attempt prior_status prior_elapsed < "$previous/$name.first.status" &&
       [[ "$prior_name" == "$name" && "$prior_attempt" == first && "$prior_status" == 0 && "$prior_elapsed" =~ ^[0-9]+$ ]] &&
       digest="$(cat "$previous/$name.first.status" "$previous/$name.first.log" | sha256sum)" &&
       [[ "$digest" == "$(cat "$previous/$name.first.sha256")" ]]; then
      cp "$previous/$name.first.log" "$log" && cp "$previous/$name.first.status" "$result" && cp "$previous/$name.first.sha256" "$proof" || return 1
      echo "MARE_CASE_REUSED=$name source=$source_sha run=$run_id attempt=$((run_attempt - 1))"
      return 0
    fi
  fi
  printf 'MARE_CASE_BEGIN=%s ATTEMPT=%s\n' "$name" "$attempt"
  if (cd "$TMP" && timeout --verbose --kill-after=15s 600s stdbuf -oL -eL "$LUAU" "${args[@]}") 2>&1 | tee "$log" | sed -u "s/^/[$name:$attempt] /"; then
    codes=("${PIPESTATUS[@]}")
  else
    codes=("${PIPESTATUS[@]}")
  fi
  status="${codes[0]}"
  if [[ "${codes[1]}" != 0 || "${codes[2]}" != 0 ]]; then status=125; fi
  printf '%s\t%s\t%s\t%s\n' "$name" "$attempt" "$status" "$((SECONDS - started))" > "$result" || return 1
  if (( status == 0 )); then
    cat "$result" "$log" | sha256sum > "$proof" || return 1
  fi
  printf 'MARE_CASE_END=%s ATTEMPT=%s EXIT=%s SECONDS=%s\n' "$name" "$attempt" "$status" "$((SECONDS - started))"
}

# [논리 검사 병렬화] 긴 시뮬레이션부터 시작하고 빈 슬롯에 다음 독립 사례를 넣는다.
# CPU 수에 맞춰 동시 실행을 제한하되 기존 최대 7개와 전수 검사 범위를 유지한다.
cases=(nations view-1 view-2 view-3 view-4 economy core action_combat weapons save_compat tts_budget knowledge_battle jobskills resident_life resident_sim story_links economy_sim naval_sim)
if [[ "$qa_scope" == scene || "$qa_scope" == asset_metadata ]]; then
  cases=(economy core action_combat weapons save_compat tts_budget knowledge_battle jobskills resident_life resident_sim story_links economy_sim naval_sim)
  echo "MARE_QA_DEFERRED=NATIONS_AND_VIEW_SHARDS:FULL_MAIN_OR_RELEASE"
fi
workers="$(nproc 2>/dev/null || printf '2\n')"
if [[ ! "$workers" =~ ^[1-9][0-9]*$ ]]; then workers=2; fi
if (( workers > 7 )); then workers=7; fi
echo "MARE_LOGIC_WORKERS=$workers"
pids=()
declare -A seen_cases=()
for name in "${cases[@]}"; do
  if [[ -n "${seen_cases[$name]:-}" ]]; then echo "MARE_DUPLICATE_LOGIC_CASE=$name" >&2; exit 1; fi
  seen_cases[$name]=1
done
infra_failed=0
for name in "${cases[@]}"; do
  if (( ${#pids[@]} >= workers )); then
    finished=''
    if wait -n -p finished "${pids[@]}"; then
      :
    elif [[ -n "${finished:-}" ]]; then
      infra_failed=1
    fi
    # 아주 짧은 작업이 wait 전에 끝났거나 wait -p 미지원이면 기존 PID를 직접 회수한다.
    if [[ -z "${finished:-}" ]]; then
      finished="${pids[0]}"
      wait "$finished" || infra_failed=1
    fi
    remaining=()
    for pid in "${pids[@]}"; do
      if [[ "$pid" != "$finished" ]]; then remaining+=("$pid"); fi
    done
    pids=("${remaining[@]}")
  fi
  (trap - EXIT; run_logic_case "$name" first) &
  pids+=("$!")
done
for pid in "${pids[@]}"; do wait "$pid" || infra_failed=1; done

# 한 번에 하나만 재검사해 과부하를 줄인다. 전체 추가 실행은 최대 20분 예산으로 제한한다.
# 예산이 부족하거나 기록이 없으면 실패 상태를 유지하며 통과로 간주하지 않는다.
retry_started=$SECONDS
final_failed=$infra_failed
for name in "${cases[@]}"; do
  first="$LOG_DIR/$name.first.status"
  if [[ ! -s "$first" ]]; then
    echo "MARE_CASE_MISSING=$name" >&2
    final_failed=1
    continue
  fi
  cat "$first" >> "$LOG_DIR/summary.tsv"
  IFS=$'\t' read -r recorded attempt status elapsed < "$first"
  if [[ "$recorded" != "$name" || "$attempt" != first || ! "$status" =~ ^[0-9]+$ ]]; then
    final_failed=1
    continue
  fi
  if (( status == 0 )); then continue; fi
  # 실제 실패·입출력 오류는 그대로 차단하고 시간 초과만 재실행한다.
  if (( status != 124 )) || [[ ! -f "$LOG_DIR/$name.first.log" ]] ||
     grep -Eq 'FAIL:|[Aa]ssertion failed|stacktrace:' "$LOG_DIR/$name.first.log"; then
    echo "MARE_CASE_UNRESOLVED=$name FIRST=$status NO_RETRY" >&2
    final_failed=1
    continue
  fi
  touch "$LOG_DIR/had-retry"
  if (( SECONDS - retry_started > 600 )); then
    echo "MARE_RETRY_BUDGET_EXHAUSTED=$name" >&2
    final_failed=1
    continue
  fi
  echo "MARE_RETRY_FAILED_CASE=$name ORIGINAL_EXIT=$status"
  if ! run_logic_case "$name" retry; then final_failed=1; continue; fi
  retry="$LOG_DIR/$name.retry.status"
  cat "$retry" >> "$LOG_DIR/summary.tsv"
  IFS=$'\t' read -r retry_name retry_attempt retry_status retry_elapsed < "$retry"
  if [[ "$retry_name" == "$name" && "$retry_attempt" == retry && "$retry_status" == 0 && "$status" == 124 ]] &&
      ! grep -Eq 'FAIL:|[Aa]ssertion failed|stacktrace:' "$LOG_DIR/$name.first.log"; then
    echo "MARE_TIMEOUT_RECOVERED=$name"
  else
    echo "MARE_CASE_UNRESOLVED=$name FIRST=$status RETRY=$retry_status" >&2
    final_failed=1
  fi
done
echo "MARE_LOGIC_PARALLEL_SECONDS=$((SECONDS - logic_started)) CASES=${#cases[@]} FINAL_EXIT=$final_failed"
if (( final_failed != 0 )); then exit 1; fi

echo "== 문화권 표 검사 =="
{ cat "$ROOT/tests/cultures_stub.luau"; sed "1d" "$ROOT"/src/ReplicatedStorage/Shared/PortCultures.luau; } > "$TMP/Shared/PortCultures.luau"
(cd "$TMP" && "$LUAU" cultures.test.luau)

if [[ "$qa_scope" == scene ]] && ! grep -Fxq -e roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau -e roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau "$scope_file"; then
  echo "MARE_QA_DEFERRED=UNCHANGED_PORT_SMOKE:FULL_MAIN_OR_RELEASE"
  exit 0
fi
echo "== 항구 스모크 빌드 =="
SM="$TMP/smoke"; mkdir -p "$SM"
cp "$ROOT"/src/ReplicatedStorage/Shared/{Ports,AssetIds,PortBuildings,PortBuildingFinish,PortFacilityFacade,OfficialAdvancedRig,Voyage,Ships,ProductionChains,ResidentLife,CityInvestmentPresentation}.luau "$SM/"
{ cat "$ROOT/tests/smoke_prelude.luau"; sed 1d "$ROOT"/src/ReplicatedStorage/Shared/PortIdentity.luau; } > "$SM/PortIdentity.luau"
sed -i -E 's/require\(script\.Parent\.([A-Za-z0-9]+)\)/require(".\/\1")/g' "$SM"/Ports.luau
cp "$ROOT"/tests/mockstate.luau "$ROOT"/tests/smoke_portscene.luau "$SM/"
{ cat "$ROOT/tests/smoke_prelude.luau"; sed 1d "$ROOT"/src/ReplicatedStorage/Shared/PortCultures.luau; } > "$SM/PortCultures.luau"
# [항구 품질 검사] 주민 아바타 생성은 기존 엔진 목업을 유지하고 품질 판단은 실제 Pose 원본을 실행한다.
# 검사기 내부에 품질 단계나 임계값을 다시 구현하지 않는다.
python3 - "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" "$SM/Pose.luau" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text(encoding="utf-8")
start = "local mobileDetailFps = "
end = "-- 주민 얼굴은 머리 메시의 원본 데칼을 사용한다."
if source.count(start) != 1 or source.count(end) != 1:
    raise SystemExit("PORT_SMOKE_POSE_SOURCE_BOUNDARY_INVALID")
left, right = source.index(start), source.index(end)
if left >= right:
    raise SystemExit("PORT_SMOKE_POSE_SOURCE_ORDER_INVALID")
quality = source[left:right]
# PortScene also uses the production shoe-country resolver. Its port catalogue
# already exists in the smoke workspace; only rewrite the Roblox module locator.
shoe_start = source.index("function Pose.residentExactShoeNation(")
shoe_end = source.index("\nend", shoe_start) + len("\nend")
shoe_nation = source[shoe_start:shoe_end].replace('require(script.Parent.Ports)', 'require("./Ports")')
for name in ("nextVisualTier", "visualTier", "visualScale"):
    if quality.count("function Pose." + name + "(") != 1:
        raise SystemExit("PORT_SMOKE_POSE_CONTRACT_MISSING:" + name)
# Roblox 서비스의 입력/렌더 이벤트만 모의한다. 판단·표본 누적 코드는 원본 그대로다.
prefix = """local State = require("./mockstate")
local Pose = { createR15 = function() return nil end }
local UserInputService = { TouchEnabled = true }
local game = { GetService = function(_, name)
    assert(name == "RunService", "PORT_SMOKE_UNKNOWN_POSE_SERVICE:" .. name)
    return {
        IsClient = function() return true end,
        RenderStepped = { Connect = function(_, callback)
            assert(type(callback) == "function" and not State.poseRenderStep)
            State.poseRenderStep = callback
        end },
    }
end }
"""
Path(sys.argv[2]).write_text(prefix + quality + "\n" + shoe_nation + "\nreturn Pose\n", encoding="utf-8")
PY
{ cat "$ROOT/tests/smoke_prelude.luau"; sed -E 's/require\(script\.Parent:WaitForChild\("([A-Za-z0-9]+)"\)\)/require(".\/\1")/g' "$ROOT"/src/ReplicatedStorage/Shared/PortScene.luau; } > "$SM/PortScene.luau"
(cd "$SM" && "$LUAU" smoke_portscene.luau)
 "$scope_file"; then
    held_pairs_only=1
    while IFS= read -r changed || [[ -n "$changed" ]]; do
      case "$changed" in
        *.glb)
          grep -Fxq -- "$changed.license.json" "$scope_file" || { held_pairs_only=0; break; };;
        *.glb.license.json)
          grep -Fxq -- "${changed%.license.json}" "$scope_file" || { held_pairs_only=0; break; };;
      esac
    done < "$scope_file"
    if (( held_pairs_only )); then qa_scope=asset_registration; fi
  fi
  # 기존 검수 실물 반입은 게임 코드와 원본을 변경하지 않는다. 정확한 세 파일 또는 수요 장부 단독만 허용.
  # 등록 회귀·색상·저장·타입·전투·주민·항구 스모크 검사는 유지한다.
  if [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/assets-wanted.json ]]; then
    qa_scope=asset_metadata
  elif [[ "$(LC_ALL=C sort "$scope_file")" == $'.github/workflows/owner-mare-essentia-assets.yml\nqa/vibe-engine-v8.test.mjs\nroblox-games/mare-essentia/assets/inbox-hold/People/resident-trial-review.json' ]]; then
    qa_scope=asset_metadata
  fi
fi
# [비공개 복장 제작] 실제 게임/등록/공용 학습 코드가 불변인 정확한 가공기 단독 수정.
# 변경 범위가 불명확하거나 삭제·신규·혼합 변경이면 원래 검사 범위를 유지한다.
if [[ -n "$scope_file" && -s "$scope_file" ]] &&
   [[ "$(cat "$scope_file")" == roblox-games/mare-essentia/docs/production/rouen-wardrobe-v1/fit.py ]] &&
   [[ "${GITHUB_EVENT_NAME:-}" == pull_request || "${GITHUB_EVENT_NAME:-}" == push ]] &&
   [[ -n "${GITHUB_EVENT_PATH:-}" && -f "$GITHUB_EVENT_PATH" ]] &&
   python3 - "$ROOT" <<'PY'
import json, os, pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
file = 'roblox-games/mare-essentia/docs/production/rouen-wardrobe-v1/fit.py'
def git(*args):
    return subprocess.check_output(['git', '-C', str(root), *args], stderr=subprocess.DEVNULL).decode().strip()
try:
    event = json.loads(pathlib.Path(os.environ['GITHUB_EVENT_PATH']).read_text(encoding='utf-8'))
    if os.environ['GITHUB_EVENT_NAME'] == 'pull_request':
        pr = event['pull_request']
        base, head = pr['base']['sha'], pr['head']['sha']
        if pr['base']['ref'] != 'main' or not all(re.fullmatch(r'[0-9a-f]{40}', x) for x in (base, head)):
            raise ValueError('unknown PR scope')
        if git('rev-parse', 'HEAD^1') != base or git('rev-parse', 'HEAD^2') != head:
            raise ValueError('unverified merge parents')
    else:
        base, head = event['before'], event['after']
        if event['ref'] != 'refs/heads/main' or not all(re.fullmatch(r'[0-9a-f]{40}', x) for x in (base, head)):
            raise ValueError('unknown push scope')
        if git('rev-parse', 'HEAD') != head or git('rev-parse', 'HEAD^1') != base:
            raise ValueError('unverified push parents')
    if git('diff', '--no-ext-diff', '--no-renames', '--name-status', base, 'HEAD', '--') != 'M\t' + file:
        raise ValueError('not private wardrobe authoring only')
except (KeyError, OSError, ValueError, TypeError, subprocess.CalledProcessError):
    sys.exit(1)
PY
then
  qa_scope=wardrobe_authoring
fi
if [[ "${1:-}" == scope ]]; then printf '%s\n' "$qa_scope"; exit 0; fi

# 기존 로직 검사 단계에서 가공기 구문만 확인한다. 실제 가공·보안·권리·착용 검증은 기존 책임 실행기가 유지한다.
if [[ "$qa_scope" == wardrobe_authoring && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  python3 - "$ROOT/docs/production/rouen-wardrobe-v1/fit.py" <<'PY'
import ast, pathlib, sys
ast.parse(pathlib.Path(sys.argv[1]).read_text(encoding='utf-8'))
PY
  echo "MARE_DEVELOPMENT_QA_SCOPE=wardrobe_authoring"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_CODE_AND_ASSETS"
  exit 0
fi

# 문서만 변경된 정확한 PR은 기존 보안/전체 공통 검사에 맡기고 Luau 시뮬레이션을 반복하지 않는다.
if [[ "$qa_scope" == art_docs && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  echo "MARE_DEVELOPMENT_QA_SCOPE=art_docs"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_CODE_AND_ASSETS"
  exit 0
fi

if [[ "$qa_scope" == encyclopedia_content && "${1:-}" == "" ]]; then
  git -C "$ROOT" diff --check HEAD^1 HEAD --
  python3 - "$ROOT" <<'PY'
import ast, json, pathlib, re, subprocess, sys
root = pathlib.Path(sys.argv[1])
script = root / "tools/encyclopedia-wiki-bake.py"
ast.parse(script.read_text(encoding="utf-8"))
def unique(pairs):
    result = {}
    for key, title in pairs:
        if key in result or not re.fullmatch(r"[a-z][a-z0-9_]*", key):
            raise ValueError("invalid or duplicate encyclopedia card ID: " + key)
        if not isinstance(title, str) or not title.strip() or len(title) > 160 or re.search(r"[\x00-\x1f|#<>]", title):
            raise ValueError("invalid encyclopedia title: " + key)
        result[key] = title
    return result
mapping = json.loads((root / "tools/encyclopedia-wiki-sources.json").read_text(encoding="utf-8"), object_pairs_hook=unique)
catalog = json.loads(subprocess.check_output([sys.executable, str(script), "--catalog-report"], encoding="utf-8"))
knowledge = (root / "src/ReplicatedStorage/Shared/KnowledgeCards.luau").read_text(encoding="utf-8")
known = set(re.findall(r'^\s*\{\s*"([a-z][a-z0-9_]*)",\s*"[^"]+",\s*"[A-Za-z]+"', knowledge.split("\nlocal Articles:", 1)[0], re.M))
fiction = {card["id"] for card in catalog["game_fiction"]}
invalid = mapping.keys() - known | mapping.keys() & fiction
if invalid or not catalog["total"]:
    raise ValueError("invalid encyclopedia source keys: " + ", ".join(sorted(invalid)))
print("MARE_ENCYCLOPEDIA_SOURCE_CONTRACT=PASS")
PY
  echo "MARE_DEVELOPMENT_QA_SCOPE=encyclopedia_content"
  exit 0
fi

# 등록 도구 변경은 기존 Vibe QA의 JavaScript 구문·등록기 회귀와 보안 검사 대상이다.
# 이 실행기는 기존 자산 장부 검사만 수행하며 변경되지 않은 Luau 게임 로직은 실행하지 않는다.
if [[ "$qa_scope" == asset_registration && "${1:-}" == "" ]]; then
  echo "MARE_DEVELOPMENT_QA_SCOPE=asset_registration"
  echo "== 에셋 등록 검사 =="
  python3 "$ROOT/tools/devloop/asset_check.py" "$ROOT"
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_LOGIC"
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/Shared" "$TMP/Services"
cp "$ROOT"/src/ReplicatedStorage/Shared/*.luau "$TMP/Shared/"
cp "$ROOT"/src/ServerScriptService/Services/*.luau "$TMP/Services/"
cp "$ROOT"/tests/*.luau "$TMP/"
# Roblox 엔진 전용 장면과 카드 UI는 CLI 타입 검사 대상에서 제외한다.
rm -f "$TMP"/Shared/PortScene.luau "$TMP"/Shared/VoyageScene.luau "$TMP"/Shared/FieldScene.luau "$TMP"/Shared/CommonVFX.luau "$TMP"/Shared/CommonMotion.luau "$TMP"/Shared/FieldMotion.luau "$TMP"/Shared/FieldMonsterVisual.luau "$TMP"/Shared/Pose.luau "$TMP"/Shared/Flags.luau "$TMP"/Shared/NavalBattle.luau "$TMP"/Shared/Sfx.luau "$TMP"/Shared/CardGallery.luau "$TMP"/Shared/DeckBuilder.luau "$TMP"/Shared/PortCultures.luau "$TMP"/Shared/CardSymbols.luau "$TMP"/Shared/CardTheme.luau "$TMP"/Shared/DiscoveryStage.luau "$TMP"/Shared/PlacementOverrides.luau "$TMP"/Shared/BattleButtonFx.luau "$TMP"/Shared/DevChecks.luau

sed -i -E 's/require\(script\.Parent\.([A-Za-z0-9]+)\)/require(".\/\1")/g' "$TMP"/Shared/*.luau "$TMP"/Services/*.luau

if [ "${1:-}" = "balance" ]; then
  (cd "$TMP" && "$LUAU" balance.luau)
  exit 0
fi

if [ "${1:-}" = "quality" ]; then
  (cd "$TMP" && "$LUAU" gen_quality.luau)
  exit 0
fi

if [ "${1:-}" = "catalog" ]; then
  (cd "$TMP" && "$LUAU" gen_catalog.luau)
  exit 0
fi

echo "MARE_DEVELOPMENT_QA_SCOPE=$qa_scope"
echo "MARE_DEVELOPMENT_QA_REQUIRED=SYNTAX,TYPE,CHANGED_FEATURE,DUPLICATE"

# [촬영 명령 선검사] 실제 Studio 슬롯을 사용하기 전에 변경된 촬영 명령의 Luau 구문을 검사한다.
# 전체 검증(변경 범위 불명)에서는 정본 자동검수 스크립트를 확인한다. 동일 코드만 한 번 컴파일한다.
COMPILE="${LUAU_DIR:+$LUAU_DIR/}luau-compile"
if ! command -v "$COMPILE" >/dev/null 2>&1 && [ ! -x "$COMPILE" ]; then
  echo "MARE_SYNTAX_COMPILER_MISSING" >&2; exit 1
fi
python3 - "$ROOT" "$COMPILE" "$scope_file" <<'PY'
import concurrent.futures, json, os, pathlib, subprocess, sys, tempfile
root = pathlib.Path(sys.argv[1])
compiler = sys.argv[2]
scope = pathlib.Path(sys.argv[3]) if sys.argv[3] else None
prefix = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/'
if scope and scope.is_file() and scope.stat().st_size:
    scripts = [root / 'tools/devloop/studio-scripts' / pathlib.Path(p).name
               for p in scope.read_text(encoding='utf-8').splitlines()
               if p.startswith(prefix) and p.endswith('.json') and not pathlib.Path(p).name.startswith('_')]
    scripts = [p for p in scripts if p.is_file()]
    if 'roblox-games/mare-essentia/tests/run.sh' in scope.read_text(encoding='utf-8').splitlines():
        scripts.append(root / 'tools/devloop/studio-scripts/mare-qa-click.json')
else:
    scripts = [root / 'tools/devloop/studio-scripts/mare-qa-click.json']
commands = {}
for script in sorted(set(scripts)):
    steps = json.loads(script.read_text(encoding='utf-8'))
    if not isinstance(steps, list):
        raise SystemExit(f'MARE_STUDIO_SCRIPT_INVALID={script.name}')
    for i, step in enumerate(steps):
        if step.get('type') in ('luau', 'click_from_luau'):
            code = step.get('code')
            if not isinstance(code, str) or not code.strip():
                raise SystemExit(f'MARE_STUDIO_COMMAND_INVALID={script.name}:{i}')
            commands.setdefault(code, []).append(f'{script.name}:{i}')
if commands:
    with tempfile.TemporaryDirectory() as temp:
        def check(item):
            i, (code, locations) = item
            file = pathlib.Path(temp) / f'{i}.luau'
            file.write_text(code, encoding='utf-8')
            result = subprocess.run([compiler, '--null', str(file)], capture_output=True, text=True)
            return locations, result.returncode, result.stderr or result.stdout
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(4, os.cpu_count() or 1)) as pool:
            failures = [(loc, msg) for loc, status, msg in pool.map(check, enumerate(commands.items())) if status]
        for locations, message in failures:
            print(f'MARE_STUDIO_COMMAND_SYNTAX_FAIL={",".join(locations)}: {message.strip()}', file=sys.stderr)
        if failures:
            raise SystemExit(1)
    print(f'MARE_STUDIO_COMMAND_SYNTAX_PASS=unique:{len(commands)} total:{sum(map(len, commands.values()))}')
else:
    print('MARE_STUDIO_COMMAND_SYNTAX=NO_CHANGED_SCRIPT')
PY

echo "== 린트(반복 실수 패턴) =="
LINT="$ROOT/../../tools/devloop/lint_luau.py"
bash "$ROOT/tests/lint_selftest.sh" "$LINT"
python3 "$LINT" "$ROOT"
if git -C "$ROOT" rev-parse --verify -q origin/main >/dev/null 2>&1; then
  python3 "$LINT" "$ROOT" --diff origin/main || echo "경고: 변경분 린트 위반(기본 도형·디버그 출력 추가) — 검토 필요"
fi

echo "== 에셋 등록 검사 =="
python3 "$ROOT/tools/devloop/asset_check.py" "$ROOT"

# [런던 등록 회귀] 등록기·자산 변경과 전체 검증에서는 기존 등록기를 그대로 검증한다.
if [[ "$qa_scope" != scene ]]; then
echo "== 런던 GLB 등록 검사 회귀 =="
python3 - "$ROOT/../../tools/devloop/register_asset.py" <<'PY'
import hashlib, json, pathlib, struct, subprocess, sys, tempfile
registrar = pathlib.Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as tmp:
    base = pathlib.Path(tmp)
    root = base / "mare-essentia"
    inbox = root / "assets/inbox/Town"
    town = root / "assets/town"
    inbox.mkdir(parents=True)
    town.mkdir()
    policy = base / "company-learning"
    policy.mkdir()
    (policy / "platform-release-roadmap.json").write_text(json.dumps({
        "livingMotionVisualQualityContract": {"assetAdaptation": {"contentSafety": {"blockedAssets": []}}}
    }))
    original = town / "original.glb"
    original.write_bytes(b"original-source-fixture")
    source = str(original)
    digest = lambda b: hashlib.sha256(b).hexdigest()
    blob = lambda b: hashlib.sha1(("blob %d\0" % len(b)).encode() + b).hexdigest()
    (root / "assets-registered.json").write_text(json.dumps({"assets": {
        "Town/original": {"source": source, "license": "CC0-1.0", "usePermissionGranted": True}
    }}))
    (root / "assets/SOURCES.md").touch()
    model = inbox / "london_test.glb"
    proof = model.with_suffix(".glb.license.json")
    def make_model(count=3):
        document = {"nodes": [{"mesh": 0}], "meshes": [{"primitives": [{"indices": 0}]}],
                    "accessors": [{"count": count}]}
        chunk = json.dumps(document).encode()
        chunk += b" " * (-len(chunk) % 4)
        binary = struct.pack("<II", 4, 0x004e4942) + b"\0" * 4
        return struct.pack("<4sIIII", b"glTF", 2, 20 + len(chunk) + len(binary), len(chunk), 0x4e4f534a) + chunk + binary
    data = make_model()
    model.write_bytes(data)
    meta = {"license": "CC0-1.0", "author": "fixture", "source": "https://example.com/source",
            "sha256": digest(data), "bytes": len(data), "triangles": 1, "derived": True,
            "modification": "fixture", "originalFiles": [{"repositoryPath": source,
            "license": "CC0-1.0", "originalUrl": "https://example.com/source",
            "sha256": digest(original.read_bytes()), "gitBlobSha1": blob(original.read_bytes())}]}
    def run(expected, marker=None, dry=True, partial=False):
        args = [sys.executable, "-O", str(registrar), str(root), "--kind=Town", "--prefix=london_"]
        if dry: args.append("--dry-run")
        if partial: args.append("--allow-partial")
        result = subprocess.run(args, cwd=base, capture_output=True, text=True)
        if result.returncode != expected or (marker and marker not in result.stdout):
            raise SystemExit("MARE_LONDON_REGISTRATION_REGRESSION: " + result.stdout + result.stderr)
        if dry and not model.exists():
            raise SystemExit("MARE_LONDON_DRY_RUN_MUTATED_SOURCE")
    proof.write_text(json.dumps(meta))
    run(0)
    proof.write_text(json.dumps(dict(meta, triangles=2)))
    run(1, "ASSET_TRIANGLE_COUNT_MISMATCH")
    proof.write_text("{")
    run(1, "라이선스 증빙 읽기 실패")
    bad = make_model(4)
    model.write_bytes(bad)
    proof.write_text(json.dumps(dict(meta, sha256=digest(bad), bytes=len(bad))))
    run(1, "ASSET_TRIANGLE_LAYOUT_INVALID")
    model.write_bytes(data)
    proof.write_text(json.dumps(dict(meta, sha256="0" * 64)))
    run(1, "ASSET_BINARY_HASH_OR_SIZE_MISMATCH")
    proof.write_text(json.dumps(meta))
    duplicate = town / "duplicate.glb"
    duplicate.write_bytes(data)
    run(1, "중복")
    duplicate.unlink()
    # 한 건이 실패해도 합격 원본만 이동하고 거부 원본·증빙은 그대로 둔다.
    rejected = inbox / "london_rejected.glb"
    rejected_data = make_model(6)
    rejected.write_bytes(rejected_data)
    rejected_proof = rejected.with_suffix(".glb.license.json")
    rejected_meta = dict(meta, sha256=digest(rejected_data), bytes=len(rejected_data), triangles=3)
    rejected_proof.write_text(json.dumps(rejected_meta))
    run(1, "ASSET_TRIANGLE_COUNT_MISMATCH", dry=False)
    if not model.exists(): raise SystemExit("MARE_LONDON_STRICT_GATE_MUTATED_SOURCE")
    run(0, "MARE_LONDON_STAGING_PARTIAL: ready=1 rejected=1", dry=False, partial=True)
    if rejected.read_bytes() != rejected_data or json.loads(rejected_proof.read_text()) != rejected_meta or (town / rejected.name).exists():
        raise SystemExit("MARE_LONDON_REJECTED_SOURCE_NOT_PRESERVED")
    if (root / "assets/SOURCES.md").read_text():
        raise SystemExit("MARE_LONDON_UNREGISTERED_SOURCE_LEDGER_WRITE")
    if model.exists() or proof.exists() or (town / model.name).read_bytes() != data or not (town / proof.name).exists():
        raise SystemExit("MARE_LONDON_VALIDATED_SOURCE_NOT_STAGED")
    # 기존 런던 회귀에 전체 항구의 실제 입고 선별과 부분 성공을 추가한다.
    docs = root / "docs"
    (docs / "ports").mkdir(parents=True)
    # Keep the synthetic registrar root aligned with the exact Town scope inputs.
    (docs / "residents").mkdir()
    (docs / "residents/OUTFIT_SPEC.md").write_text("| iberia | test culture |\n", encoding="utf-8")
    (docs / "ports/CULTURE_SET.md").write_text("| `bld_well` | test Town slot |\n", encoding="utf-8")
    (docs / "port_asset_prompts.csv").write_text(
        "port_id,port,asset_id\namsterdam,Amsterdam,amsterdam_house_2\n", encoding="utf-8")
    (docs / "ports/amsterdam.md").write_text(
        "#### `amsterdam_bank_1` — bank\n#### `amsterdam_guild_1` — guild\n#### `amsterdam_workers` — workers\n",
        encoding="utf-8")
    def port_fixture(name, count, recorded=None):
        target = inbox / (name + ".glb")
        binary = make_model(count)
        target.write_bytes(binary)
        target.with_suffix(".glb.license.json").write_text(json.dumps(dict(meta,
            sha256=digest(binary), bytes=len(binary), triangles=count // 3 if recorded is None else recorded)))
        return target
    valid = [port_fixture("amsterdam_house_2", 9), port_fixture("amsterdam_bank_1", 12)]
    wrong = port_fixture("amsterdam_guild_1", 15, 99)
    excluded = [port_fixture("amsterdam_workers", 18), port_fixture("amsterdam_unknown_test", 21)]
    args = [sys.executable, "-O", str(registrar), str(root), "--kind=Town", "--port-assets"]
    result = subprocess.run(args + ["--dry-run"], cwd=base, capture_output=True, text=True)
    if result.returncode != 1 or "ASSET_TRIANGLE_COUNT_MISMATCH" not in result.stdout or not all(x.exists() for x in valid + [wrong] + excluded):
        raise SystemExit("MARE_PORT_STRICT_REGRESSION: " + result.stdout + result.stderr)
    result = subprocess.run(args + ["--allow-partial"], cwd=base, capture_output=True, text=True)
    if result.returncode != 0 or "MARE_PORT_STAGING_PARTIAL: ready=2 rejected=2" not in result.stdout:
        raise SystemExit("MARE_PORT_PARTIAL_REGRESSION: " + result.stdout + result.stderr)
    for model in valid:
        if model.exists() or model.with_suffix(".glb.license.json").exists() or not (town / model.name).is_file() or not (town / (model.name + ".license.json")).is_file():
            raise SystemExit("MARE_PORT_VALID_SOURCE_NOT_STAGED:" + model.name)
    for model in [wrong] + excluded:
        if not model.is_file() or not model.with_suffix(".glb.license.json").is_file() or (town / model.name).exists():
            raise SystemExit("MARE_PORT_REJECTED_OR_OUT_OF_SCOPE_MUTATED:" + model.name)
    if (root / "assets/SOURCES.md").read_text():
        raise SystemExit("MARE_PORT_UNREGISTERED_SOURCE_LEDGER_WRITE")
print("MARE_PORT_REGISTRATION_REGRESSION=PASS")
print("MARE_LONDON_REGISTRATION_REGRESSION=PASS")
PY
else
  echo "MARE_QA_DEFERRED=UNRELATED_REGISTRATION_FIXTURE:FULL_MAIN_OR_RELEASE"
fi

# [전투 화면 회귀] Roblox 전용 3D 장면은 엔진 실행 대신 원본 Luau 문법을 컴파일 검증한다.
# 원래 클라이언트 검사·병합 충돌 검사 유지, 새 우회 실행기 없이 기존 테스트에서 직접 확인.
if grep -n '^<<<<<<<\|^>>>>>>>' "$ROOT"/src/StarterPlayer/*.luau "$ROOT"/src/ReplicatedStorage/Shared/*.luau "$ROOT"/src/ServerScriptService/*.luau "$ROOT"/src/ServerScriptService/Services/*.luau; then
  echo "병합 충돌 표식이 남아 있어요"; exit 1
fi
if command -v "$COMPILE" >/dev/null 2>&1 || [ -x "$COMPILE" ]; then
  echo "== 클라이언트·전투 장면 컴파일 검사 =="
  "$COMPILE" --null "$ROOT/src/StarterPlayer/Game.client.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/FieldScene.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/PortScene.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/CardSymbols.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/CardTheme.luau" >/dev/null
  "$COMPILE" --null "$ROOT/src/ReplicatedStorage/Shared/VoyageScene.luau" >/dev/null
  # 장면 전용 검사에는 위의 기존 책임 파일만 컴파일한다. 전체 모드에서 다른 원본도 검증한다.
  if [[ "$qa_scope" != scene ]]; then
  while IFS= read -r -d '' source; do
    case "$source" in
      "$ROOT/src/StarterPlayer/Game.client.luau"|"$ROOT/src/ReplicatedStorage/Shared/FieldScene.luau"|"$ROOT/src/ReplicatedStorage/Shared/PortScene.luau"|"$ROOT/src/ReplicatedStorage/Shared/Pose.luau"|"$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau"|"$ROOT/src/ReplicatedStorage/Shared/CardSymbols.luau"|"$ROOT/src/ReplicatedStorage/Shared/CardTheme.luau"|"$ROOT/src/ReplicatedStorage/Shared/VoyageScene.luau") continue;;
    esac
    "$COMPILE" --null "$source" >/dev/null
  done < <(find "$ROOT/src" -type f -name '*.luau' -print0)
  fi
else
  echo "MARE_SYNTAX_COMPILER_MISSING" >&2; exit 1
fi

echo "== 해전 보상 장부 통합 회귀 검사 =="
python3 - "$ROOT/src/StarterPlayer/Game.client.luau" "$ROOT/src/ReplicatedStorage/Shared/NavalBattle.luau" <<'PY'
from pathlib import Path
import sys
client, naval = (Path(p).read_text(encoding="utf-8") for p in sys.argv[1:])
assert 'sheet.Name = "NavalSettlement"' not in naval, "MARE_DUPLICATE_NAVAL_REWARD_UI"
assert 'local receipts = opts.onSettle()' in naval and 'opts.onDone(math.floor(flair), replay == true)' in naval, "MARE_NAVAL_SETTLEMENT_CALLBACK"
assert 'action == "ResolveBattle" and result.ok and view.lastBattle and view.lastBattle.pending == false' in client, "MARE_NAVAL_REWARD_UNVERIFIED_RESPONSE"
assert 'H.checkQuestResults(naval, result.message, rewardPick)' in client and 'bossReward.naval = report' in client, "MARE_NAVAL_REWARD_QUEUE_BINDING"
assert 'fresh[1].rewardPick = rewardPick' in client and 'pickBox.Name = "QuestRewardCardPick"' in client, "MARE_NAVAL_REWARD_PICK_LEDGER"
assert 'H.call("CardPick", { index = index })' in client and 'table.concat(pending, ",") ~= pickKey' in client, "MARE_NAVAL_REWARD_PICK_SERVER"
assert 'H.deckPickShown' not in client, "MARE_NAVAL_DUPLICATE_DECK_POPUP"
assert 'd.naval.coinsDelta' in client and 'd.naval.fameDelta' in client and 'report.hullBefore, report.hullAfter, report.crewBefore, report.crewAfter' in client, "MARE_NAVAL_REWARD_METRICS"
assert 'while player.Parent and H.questResultQueueRunning and not inField and currentTab == returnTab and main.Visible do' in client, "MARE_NAVAL_REWARD_NEXT_WAVE_GUARD"
PY

echo "== 항해 중 항구 3D 연출 중단 회귀 검사 =="
python3 - "$ROOT/src/ReplicatedStorage/Shared/PortScene.luau" <<'PY'
from pathlib import Path
import sys
source = Path(sys.argv[1]).read_text(encoding="utf-8")
walk = source.index('local walkConn = RunService.PreSimulation:Connect(function(deltaTime)')
ship = source.index('local conn = RunService.Heartbeat:Connect(function()', walk)
walker_block = source[walk:source.index('local now = os.clock()', walk)]
ship_block = source[ship:source.index('local t = os.clock() - t0', ship)]
if 'if not folder.Parent or workspace:GetAttribute("VoyageActive") then return end' not in walker_block:
    raise SystemExit("MARE_PORT_OFFSCREEN_NPC_GUARD_MISSING")
if 'if not folder.Parent then return end' not in ship_block:
    raise SystemExit("MARE_PORT_DESTROYED_VISUAL_GUARD_MISSING")
if 'if workspace:GetAttribute("VoyageActive") then\n\t\t\tif not wasVoyageActive then\n\t\t\t\tsetFoam(0)\n\t\t\t\twasVoyageActive = true\n\t\t\tend\n\t\t\treturn\n\t\tend' not in ship_block:
    raise SystemExit("MARE_PORT_OFFSCREEN_SHIP_WAKE_NOT_STOPPED")
if 'wasVoyageActive = false' not in source:
    raise SystemExit("MARE_PORT_WAKE_MUST_RESET_AFTER_VOYAGE")
if 'folder.Destroying:Connect(function()\n\t\twalkConn:Disconnect()' not in source:
    raise SystemExit("MARE_PORT_NPC_CONNECTION_CLEANUP_MISSING")
if 'folder.Destroying:Connect(function()\n\t\tconn:Disconnect()' not in source:
    raise SystemExit("MARE_PORT_SHIP_CONNECTION_CLEANUP_MISSING")
# [항구 조명] 원래 주야 변화와 창문 조명은 유지하되 파괴/이탈된 조명 참조만 제거한다.
climate = source.index('local climateConn = RunService.Heartbeat:Connect(function()')
window = source[climate:source.index('if snow then', source.index('if rays then rays.Intensity', climate))]
if 'for index = #lights, 1, -1 do' not in window:
    raise SystemExit("MARE_PORT_REMOVED_LIGHT_PRUNE_LOOP_MISSING")
if 'if not entry.light:IsDescendantOf(folder) then\n\t\t\t\ttable.remove(lights, index)' not in window:
    raise SystemExit("MARE_PORT_REMOVED_LIGHT_REFERENCE_NOT_RELEASED")
if 'entry.light.Brightness = entry.brightness * (0.16 + 2.15 * night)' not in window:
    raise SystemExit("MARE_PORT_DAY_NIGHT_LIGHT_CYCLE_CHANGED")
if 'window.Transparency = math.clamp(0.92 - night * 0.78, 0.14, 0.92)' not in window:
    raise SystemExit("MARE_PORT_WINDOW_NIGHT_GLOW_CHANGED")
# [승인된 모델] 원래 Loader에서 실측 3축 크기·NaN·무한값을 감사하고 원본 모델은 교체하지 않는다.
root = Path(sys.argv[1]).parents[3]
loader = (root / "src/ServerScriptService/AssetLoader.server.luau").read_text(encoding="utf-8")
if 'pcall(model.GetBoundingBox, model)' not in loader:
    raise SystemExit("MARE_MODEL_REAL_BOUNDS_AUDIT_MISSING")
if 'bounds.X > 0.0001 and bounds.Y > 0.0001 and bounds.Z > 0.0001' not in loader:
    raise SystemExit("MARE_MODEL_EMPTY_GEOMETRY_CHECK_MISSING")
if 'bounds.X < math.huge and bounds.Y < math.huge and bounds.Z < math.huge' not in loader:
    raise SystemExit("MARE_MODEL_INVALID_GEOMETRY_CHECK_MISSING")
if 'if studioAudit then\n\t\t\t\t\t\tgeometryChecked += 1' not in loader:
    raise SystemExit("MARE_MODEL_AUDIT_MUST_NOT_ALTER_LIVE_GAME")
if 'MareModelGeometryAuditState' not in loader or 'MareModelGeometryAudit' not in loader:
    raise SystemExit("MARE_MODEL_GEOMETRY_AUDIT_RESULT_MISSING")
# [R15 보정] 기존 관절을 중복 생성하지 않으면서 부족한 관절과 180도 뒤집힌 팔을 복구한다.
pose = (root / "src/ReplicatedStorage/Shared/Pose.luau").read_text(encoding="utf-8")
if 'if joints < 15 and humanoid and not hasNativeConstraints then' not in pose:
    raise SystemExit("MARE_R15_INCOMPLETE_JOINT_REPAIR_REQUIRED")
if 'and not p1:FindFirstChild(link[1]) then' not in pose:
    raise SystemExit("MARE_R15_EXISTING_JOINT_MUST_BE_PRESERVED")
if 'if axis.Magnitude < 1e-4 then\n\t\taxis = Vector3.new(1, 0, 0)' not in pose:
    raise SystemExit("MARE_R15_OPPOSITE_ARM_AXIS_REPAIR_REQUIRED")
if 'if angle < 0.15 then' not in pose:
    raise SystemExit("MARE_R15_NEUTRAL_ARM_POSE_MUST_BE_PRESERVED")
print("MARE_PORT_OFFSCREEN_VISUAL_GATE=PASS")
print("MARE_PORT_LIGHT_LIFECYCLE=PASS")
print("MARE_MODEL_GEOMETRY_AND_R15_REPAIR=PASS")
PY

echo "== 기존 장신구 실제 가시 상태 검사 =="
python3 - "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" "$TMP/accessory_visibility.luau" <<'PY'
import pathlib, sys
pose = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
start = pose.index("-- [기존 장신구 실측]")
end = pose.index("-- [검증용 진단]", start)
block = pose[start:end]
# 실제 수염 분류표도 함께 추출하여 독립 실행 시 원본과 동일한 분류를 검증한다.
beard_start = pose.index("local NPC_BEARD_FIT = {")
beard_end = pose.index("local NPC_CULTURE_BEARD = {", beard_start)
beard_fit = pose[beard_start:beard_end]
prelude = '''
-- Use the production headwear visibility rule in this isolated Pose excerpt.
local Pose = {ResidentHeadwear = require("./Shared/ResidentHeadwear")(
    {new = function(x, y, z) return {X = x, Y = y, Z = z} end},
    {fromRGB = function(r, g, b) return {R = r / 255, G = g / 255, B = b / 255} end}
)}
local function slot(name, transparency, localTransparency)
    local part = {Transparency = transparency, LocalTransparencyModifier = localTransparency}
    function part:IsA(kind) return kind == "BasePart" end
    local worn = {Name = name}
    function worn:IsA(kind) return kind == "Model" end
    function worn:GetDescendants() return {part} end
    return worn
end
local function inspect(children, accessory)
    local attrs = {NpcVisibleAccessoryMesh = "stale", NpcExternalAccessorySelected = "stale"}
    local model = {}
    function model:GetChildren() return children end
    function model:SetAttribute(key, value) attrs[key] = value end
    local npcOutfit, accessoryVisible = true, 99
'''
postlude = '''
    return accessoryVisible, attrs.NpcVisibleAccessoryMesh, attrs.NpcExternalAccessorySelected
end
local hat = slot("R15Asset_acc_feather_hat_Head", 0, 0)
local old = slot("R15Asset_cc0_ring_1_RightHand", 0, 1)
local beard = slot("R15Asset_hair_beard_Head", 0, 0)
local hidden = slot("R15Asset_acc_ribbon_bow_Head", 1, 0)
local n, visible, external = inspect({old, hat, beard, hidden}, {"acc_feather_hat", "Head"})
assert(n == 2 and visible == "acc_feather_hat" and external == nil)
n, visible, external = inspect({old, hidden}, {"cc0_ring_1", "RightHand"})
assert(n == 0 and visible == nil and external == nil)
local ring = slot("R15Asset_cc0_ring_1_RightHand", 0, 0)
n, visible, external = inspect({hat, ring}, {"cc0_ring_1", "RightHand"})
assert(n == 2 and visible == "cc0_ring_1" and external == "cc0_ring_1")
n, visible, external = inspect({hat, old}, {"cc0_ring_1", "RightHand"})
assert(n == 1 and visible == "acc_feather_hat" and external == nil)
n, visible, external = inspect({beard}, nil)
assert(n == 1 and visible == nil and external == nil)
for _, name in {"hair_mustache", "hair_goatee", "hair_beard_long", "hair_beard_curly", "hair_beard_split", "hair_beard_coiled"} do
    local variant = slot("R15Asset_" .. name .. "_Head", 0, 0)
    n, visible, external = inspect({variant}, nil)
    assert(n == 1 and visible == nil and external == nil, name)
    n, visible, external = inspect({slot("R15Asset_" .. name .. "_Head", 0, 1)}, nil)
    assert(n == 0 and visible == nil and external == nil, name)
end
print("MARE_EXISTING_ACCESSORY_VISIBILITY=PASS")
'''
pathlib.Path(sys.argv[2]).write_text(beard_fit + prelude + block + postlude, encoding="utf-8")
PY
(cd "$TMP" && "$LUAU" accessory_visibility.luau)

echo "== 무기 연타·아이콘 스킬·저장 회귀 검사 =="
(cd "$ROOT/../.." && node --test qa/mare-essentia-datastore-name.test.mjs)

echo "== 최상위 local 한도(레지스터 200) =="
# 클라이언트 진입 스크립트는 최상위 local 이 200을 넘으면 컴파일 자체가 실패한다(게임 화면이 안 뜸).
# 여유가 3 미만이면 실패: python3 tools/luau_local_budget.py fix <파일> 로 자동 조절하거나 새 변수는 do 블록/H 테이블에.
if command -v "$COMPILE" >/dev/null 2>&1 || [ -x "$COMPILE" ]; then
  LUAU_COMPILE="$(command -v "$COMPILE" || echo "$COMPILE")" python3 "$ROOT/tools/luau_local_budget.py" check "$ROOT/src/StarterPlayer/Game.client.luau" --min 3
fi
echo "== 256색 자산 금지 =="
# 2026-11-24 오너 지시: 256색(팔레트·감색) 원화·UI 자산 등록 금지. 옛 자산은 docs/assets/legacy_256color.txt 교체 대상.
if [[ "${GITHUB_EVENT_NAME:-}" == pull_request && -n "${GITHUB_SHA:-}" &&
      "$(git -C "$ROOT" rev-parse HEAD)" == "$GITHUB_SHA" ]] &&
   git -C "$ROOT" rev-parse --verify 'HEAD^2' >/dev/null 2>&1 &&
   git -C "$ROOT" diff --quiet HEAD^1 HEAD -- \
     ':(top,glob,icase)**/*.png' ':(top,glob,icase)**/*.jpg' ':(top,glob,icase)**/*.jpeg' \
     ':(top)roblox-games/mare-essentia/assets-registered.json' \
     ':(top)roblox-games/mare-essentia/docs/assets/legacy_256color.txt' \
     ':(top)tools/devloop/asset_color_check.py'; then
  echo "MARE_QA_DEFERRED=UNCHANGED_ASSET_COLOR:FULL_MAIN_OR_RELEASE"
elif python3 -c "import PIL" >/dev/null 2>&1; then
  python3 "$ROOT/../../tools/devloop/asset_color_check.py" "$ROOT"
else
  echo "PIL 없음: 256색 검사 건너뜀"
fi
echo "== 타입 검사 =="
"$ANALYZE" "$TMP"/Shared/*.luau "$TMP"/Services/*.luau "$TMP/logic.test.luau" "$TMP/knowledge_battle.test.luau" "$TMP/action_combat.test.luau" "$TMP/economy.test.luau" "$TMP/jobskills.test.luau" "$TMP/weapons.test.luau" "$TMP/resident_life.test.luau" "$TMP/resident_sim.test.luau" "$TMP/save_compat.test.luau" "$TMP/save_fixtures.luau" "$TMP/story_links.test.luau" "$TMP/economy_sim.luau" "$TMP/tts_budget.test.luau" "$TMP/naval_sim.luau"
echo "OK"

# 독립 검사 18개를 CPU 수에 맞춘 최대 7개 슬롯에서 실행한다. 동일 소스에서 성공한 검사는 반복하지 않는다.
# 실제 CI 8분할 405초 대비 기존 4분할 294초: 추가 분할에 따른 중복 초기화 비용을 피한다.
# 시간 초과만 재검사 성공으로 복구할 수 있다. 실제 단언 실패는 재검사 결과와 무관하게 차단한다.
# 해도 표시만 바뀐 PR: 앞의 문법·타입·등록·저장 관련 정적 회귀는 유지하고
# 기존 메뉴/해도 회귀를 실행한다. 게임 전체 시뮬레이션은 main 및 출시에서 유지.
if [[ "$qa_scope" == map_ui ]]; then
  (cd "$ROOT/../.." && node --test qa/mare-flow-story-menu.test.mjs)
  echo "MARE_QA_DEFERRED=UNCHANGED_GAME_SIMULATION:FULL_MAIN_OR_RELEASE"
  exit 0
fi
echo "== 독립 로직 테스트 동적 병렬 검사 =="
logic_started=$SECONDS
LOG_DIR="${MARE_LOG_DIR:-$TMP/logic-logs}"
mkdir -p "$LOG_DIR"
git -C "$ROOT" rev-parse HEAD > "$LOG_DIR/source.sha"
printf 'case\tattempt\texit\tseconds\n' > "$LOG_DIR/summary.tsv"
# 같은 실행의 직전 회차에서 동일 체크아웃·범위·실행기가 검증된 경우에만 재사용한다.
previous="${MARE_PREVIOUS_LOG_DIR:-}"
run_id="${GITHUB_RUN_ID:-local}"
run_attempt="${GITHUB_RUN_ATTEMPT:-1}"
reuse=0
source_sha="$(cat "$LOG_DIR/source.sha")"
if [[ "${GITHUB_ACTIONS:-}" == true && "$run_id" =~ ^[0-9]+$ && "$run_attempt" =~ ^[1-9][0-9]*$ ]]; then
  luau_sha="$(sha256sum < "$(command -v "$LUAU")")"
  printf '%s\n' "$source_sha" "$run_id" "$run_attempt" "$qa_scope" "$luau_sha" > "$LOG_DIR/identity"
  if (( run_attempt > 1 )) && [[ -n "$previous" && -f "$previous/identity" ]]; then
    expected="$(printf '%s\n' "$source_sha" "$run_id" "$((run_attempt - 1))" "$qa_scope" "$luau_sha")"
    if [[ "$(cat "$previous/identity")" == "$expected" ]]; then reuse=1; fi
  fi
fi

run_logic_case() {
  local name="$1" attempt="$2" started=$SECONDS status
  local -a args
  case "$name" in
    core) args=(logic.test.luau -a core);;
    nations) args=(logic.test.luau -a nations);;
    view-[1-4]) args=(logic.test.luau -a views "${name#view-}" 4);;
    action_combat|weapons|save_compat|tts_budget|knowledge_battle|jobskills|resident_life|resident_sim|story_links|economy)
      args=("$name.test.luau");;
    economy_sim|naval_sim) args=("$name.luau");;
    *) echo "MARE_UNKNOWN_LOGIC_CASE=$name" >&2; return 1;;
  esac
  local log="$LOG_DIR/$name.$attempt.log" result="$LOG_DIR/$name.$attempt.status"
  local proof="$LOG_DIR/$name.$attempt.sha256" prior_name prior_attempt prior_status prior_elapsed digest
  local -a codes
  rm -f "$result" "$proof" "$log" || return 1
  if (( reuse )) && [[ "$attempt" == first && -f "$previous/$name.first.status" && -f "$previous/$name.first.log" && -f "$previous/$name.first.sha256" ]]; then
    if IFS=$'\t' read -r prior_name prior_attempt prior_status prior_elapsed < "$previous/$name.first.status" &&
       [[ "$prior_name" == "$name" && "$prior_attempt" == first && "$prior_status" == 0 && "$prior_elapsed" =~ ^[0-9]+$ ]] &&
       digest="$(cat "$previous/$name.first.status" "$previous/$name.first.log" | sha256sum)" &&
       [[ "$digest" == "$(cat "$previous/$name.first.sha256")" ]]; then
      cp "$previous/$name.first.log" "$log" && cp "$previous/$name.first.status" "$result" && cp "$previous/$name.first.sha256" "$proof" || return 1
      echo "MARE_CASE_REUSED=$name source=$source_sha run=$run_id attempt=$((run_attempt - 1))"
      return 0
    fi
  fi
  printf 'MARE_CASE_BEGIN=%s ATTEMPT=%s\n' "$name" "$attempt"
  if (cd "$TMP" && timeout --verbose --kill-after=15s 600s stdbuf -oL -eL "$LUAU" "${args[@]}") 2>&1 | tee "$log" | sed -u "s/^/[$name:$attempt] /"; then
    codes=("${PIPESTATUS[@]}")
  else
    codes=("${PIPESTATUS[@]}")
  fi
  status="${codes[0]}"
  if [[ "${codes[1]}" != 0 || "${codes[2]}" != 0 ]]; then status=125; fi
  printf '%s\t%s\t%s\t%s\n' "$name" "$attempt" "$status" "$((SECONDS - started))" > "$result" || return 1
  if (( status == 0 )); then
    cat "$result" "$log" | sha256sum > "$proof" || return 1
  fi
  printf 'MARE_CASE_END=%s ATTEMPT=%s EXIT=%s SECONDS=%s\n' "$name" "$attempt" "$status" "$((SECONDS - started))"
}

# [논리 검사 병렬화] 긴 시뮬레이션부터 시작하고 빈 슬롯에 다음 독립 사례를 넣는다.
# CPU 수에 맞춰 동시 실행을 제한하되 기존 최대 7개와 전수 검사 범위를 유지한다.
cases=(nations view-1 view-2 view-3 view-4 economy core action_combat weapons save_compat tts_budget knowledge_battle jobskills resident_life resident_sim story_links economy_sim naval_sim)
if [[ "$qa_scope" == scene || "$qa_scope" == asset_metadata ]]; then
  cases=(economy core action_combat weapons save_compat tts_budget knowledge_battle jobskills resident_life resident_sim story_links economy_sim naval_sim)
  echo "MARE_QA_DEFERRED=NATIONS_AND_VIEW_SHARDS:FULL_MAIN_OR_RELEASE"
fi
workers="$(nproc 2>/dev/null || printf '2\n')"
if [[ ! "$workers" =~ ^[1-9][0-9]*$ ]]; then workers=2; fi
if (( workers > 7 )); then workers=7; fi
echo "MARE_LOGIC_WORKERS=$workers"
pids=()
declare -A seen_cases=()
for name in "${cases[@]}"; do
  if [[ -n "${seen_cases[$name]:-}" ]]; then echo "MARE_DUPLICATE_LOGIC_CASE=$name" >&2; exit 1; fi
  seen_cases[$name]=1
done
infra_failed=0
for name in "${cases[@]}"; do
  if (( ${#pids[@]} >= workers )); then
    finished=''
    if wait -n -p finished "${pids[@]}"; then
      :
    elif [[ -n "${finished:-}" ]]; then
      infra_failed=1
    fi
    # 아주 짧은 작업이 wait 전에 끝났거나 wait -p 미지원이면 기존 PID를 직접 회수한다.
    if [[ -z "${finished:-}" ]]; then
      finished="${pids[0]}"
      wait "$finished" || infra_failed=1
    fi
    remaining=()
    for pid in "${pids[@]}"; do
      if [[ "$pid" != "$finished" ]]; then remaining+=("$pid"); fi
    done
    pids=("${remaining[@]}")
  fi
  (trap - EXIT; run_logic_case "$name" first) &
  pids+=("$!")
done
for pid in "${pids[@]}"; do wait "$pid" || infra_failed=1; done

# 한 번에 하나만 재검사해 과부하를 줄인다. 전체 추가 실행은 최대 20분 예산으로 제한한다.
# 예산이 부족하거나 기록이 없으면 실패 상태를 유지하며 통과로 간주하지 않는다.
retry_started=$SECONDS
final_failed=$infra_failed
for name in "${cases[@]}"; do
  first="$LOG_DIR/$name.first.status"
  if [[ ! -s "$first" ]]; then
    echo "MARE_CASE_MISSING=$name" >&2
    final_failed=1
    continue
  fi
  cat "$first" >> "$LOG_DIR/summary.tsv"
  IFS=$'\t' read -r recorded attempt status elapsed < "$first"
  if [[ "$recorded" != "$name" || "$attempt" != first || ! "$status" =~ ^[0-9]+$ ]]; then
    final_failed=1
    continue
  fi
  if (( status == 0 )); then continue; fi
  # 실제 실패·입출력 오류는 그대로 차단하고 시간 초과만 재실행한다.
  if (( status != 124 )) || [[ ! -f "$LOG_DIR/$name.first.log" ]] ||
     grep -Eq 'FAIL:|[Aa]ssertion failed|stacktrace:' "$LOG_DIR/$name.first.log"; then
    echo "MARE_CASE_UNRESOLVED=$name FIRST=$status NO_RETRY" >&2
    final_failed=1
    continue
  fi
  touch "$LOG_DIR/had-retry"
  if (( SECONDS - retry_started > 600 )); then
    echo "MARE_RETRY_BUDGET_EXHAUSTED=$name" >&2
    final_failed=1
    continue
  fi
  echo "MARE_RETRY_FAILED_CASE=$name ORIGINAL_EXIT=$status"
  if ! run_logic_case "$name" retry; then final_failed=1; continue; fi
  retry="$LOG_DIR/$name.retry.status"
  cat "$retry" >> "$LOG_DIR/summary.tsv"
  IFS=$'\t' read -r retry_name retry_attempt retry_status retry_elapsed < "$retry"
  if [[ "$retry_name" == "$name" && "$retry_attempt" == retry && "$retry_status" == 0 && "$status" == 124 ]] &&
      ! grep -Eq 'FAIL:|[Aa]ssertion failed|stacktrace:' "$LOG_DIR/$name.first.log"; then
    echo "MARE_TIMEOUT_RECOVERED=$name"
  else
    echo "MARE_CASE_UNRESOLVED=$name FIRST=$status RETRY=$retry_status" >&2
    final_failed=1
  fi
done
echo "MARE_LOGIC_PARALLEL_SECONDS=$((SECONDS - logic_started)) CASES=${#cases[@]} FINAL_EXIT=$final_failed"
if (( final_failed != 0 )); then exit 1; fi

echo "== 문화권 표 검사 =="
{ cat "$ROOT/tests/cultures_stub.luau"; sed "1d" "$ROOT"/src/ReplicatedStorage/Shared/PortCultures.luau; } > "$TMP/Shared/PortCultures.luau"
(cd "$TMP" && "$LUAU" cultures.test.luau)

if [[ "$qa_scope" == scene ]] && ! grep -Fxq -e roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau -e roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau "$scope_file"; then
  echo "MARE_QA_DEFERRED=UNCHANGED_PORT_SMOKE:FULL_MAIN_OR_RELEASE"
  exit 0
fi
echo "== 항구 스모크 빌드 =="
SM="$TMP/smoke"; mkdir -p "$SM"
cp "$ROOT"/src/ReplicatedStorage/Shared/{Ports,AssetIds,PortBuildings,PortBuildingFinish,PortFacilityFacade,OfficialAdvancedRig,Voyage,Ships,ProductionChains,ResidentLife,CityInvestmentPresentation}.luau "$SM/"
{ cat "$ROOT/tests/smoke_prelude.luau"; sed 1d "$ROOT"/src/ReplicatedStorage/Shared/PortIdentity.luau; } > "$SM/PortIdentity.luau"
sed -i -E 's/require\(script\.Parent\.([A-Za-z0-9]+)\)/require(".\/\1")/g' "$SM"/Ports.luau
cp "$ROOT"/tests/mockstate.luau "$ROOT"/tests/smoke_portscene.luau "$SM/"
{ cat "$ROOT/tests/smoke_prelude.luau"; sed 1d "$ROOT"/src/ReplicatedStorage/Shared/PortCultures.luau; } > "$SM/PortCultures.luau"
# [항구 품질 검사] 주민 아바타 생성은 기존 엔진 목업을 유지하고 품질 판단은 실제 Pose 원본을 실행한다.
# 검사기 내부에 품질 단계나 임계값을 다시 구현하지 않는다.
python3 - "$ROOT/src/ReplicatedStorage/Shared/Pose.luau" "$SM/Pose.luau" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text(encoding="utf-8")
start = "local mobileDetailFps = "
end = "-- 주민 얼굴은 머리 메시의 원본 데칼을 사용한다."
if source.count(start) != 1 or source.count(end) != 1:
    raise SystemExit("PORT_SMOKE_POSE_SOURCE_BOUNDARY_INVALID")
left, right = source.index(start), source.index(end)
if left >= right:
    raise SystemExit("PORT_SMOKE_POSE_SOURCE_ORDER_INVALID")
quality = source[left:right]
# PortScene also uses the production shoe-country resolver. Its port catalogue
# already exists in the smoke workspace; only rewrite the Roblox module locator.
shoe_start = source.index("function Pose.residentExactShoeNation(")
shoe_end = source.index("\nend", shoe_start) + len("\nend")
shoe_nation = source[shoe_start:shoe_end].replace('require(script.Parent.Ports)', 'require("./Ports")')
for name in ("nextVisualTier", "visualTier", "visualScale"):
    if quality.count("function Pose." + name + "(") != 1:
        raise SystemExit("PORT_SMOKE_POSE_CONTRACT_MISSING:" + name)
# Roblox 서비스의 입력/렌더 이벤트만 모의한다. 판단·표본 누적 코드는 원본 그대로다.
prefix = """local State = require("./mockstate")
local Pose = { createR15 = function() return nil end }
local UserInputService = { TouchEnabled = true }
local game = { GetService = function(_, name)
    assert(name == "RunService", "PORT_SMOKE_UNKNOWN_POSE_SERVICE:" .. name)
    return {
        IsClient = function() return true end,
        RenderStepped = { Connect = function(_, callback)
            assert(type(callback) == "function" and not State.poseRenderStep)
            State.poseRenderStep = callback
        end },
    }
end }
"""
Path(sys.argv[2]).write_text(prefix + quality + "\n" + shoe_nation + "\nreturn Pose\n", encoding="utf-8")
PY
{ cat "$ROOT/tests/smoke_prelude.luau"; sed -E 's/require\(script\.Parent:WaitForChild\("([A-Za-z0-9]+)"\)\)/require(".\/\1")/g' "$ROOT"/src/ReplicatedStorage/Shared/PortScene.luau; } > "$SM/PortScene.luau"
(cd "$SM" && "$LUAU" smoke_portscene.luau)

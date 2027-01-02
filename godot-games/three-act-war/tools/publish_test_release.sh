#!/usr/bin/env bash
# Publish only verified Triwar Android test releases. Do not touch other game releases.
set -euo pipefail
tag=three-act-war-latest
apk=ThreeActWar-android-test.apk
source_dir=preview/android
dist=preview/dist
test "${GITHUB_REF:-}" = refs/heads/main
[[ "$GITHUB_SHA" =~ ^[0-9a-f]{40}$ ]]
[[ "$GITHUB_RUN_NUMBER" =~ ^[1-9][0-9]*$ ]]
test "$GITHUB_RUN_NUMBER" -le 2100000000
test "$(cat "$source_dir/commit-sha.txt")" = "$GITHUB_SHA"
test "$(cat "$source_dir/version-code.txt")" = "$GITHUB_RUN_NUMBER"
cert="$(cat "$source_dir/certificate-sha256.txt")"
[[ "$cert" =~ ^[0-9a-f]{64}$ ]]
grep -Fq "package: name='com.jaewoongames.threeactwar' versionCode='$GITHUB_RUN_NUMBER'" "$source_dir/package.txt"
grep -q 'TITLE_AND_LOADING=true LOADED=26/26' "$source_dir/smoke.txt"
grep -q 'RETURN_TO_DECK=true' "$source_dir/smoke.txt"
test -s "$source_dir/ThreeActWar.apk"
(cd "$source_dir" && sha256sum -c sha256.txt)
mkdir -p "$dist"
cp "$source_dir/ThreeActWar.apk" "$dist/$apk"
(cd "$dist" && sha256sum "$apk" > "$apk.sha256")
export TRI_WAR_CERT="$cert" TRI_WAR_DIST="$dist" TRI_WAR_APK="$apk"
python3 - <<'PY'
import hashlib,json,os,pathlib
p=pathlib.Path(os.environ["TRI_WAR_DIST"])/os.environ["TRI_WAR_APK"]
data={"game":"three-act-war","package":"com.jaewoongames.threeactwar","channel":"test","versionCode":int(os.environ["GITHUB_RUN_NUMBER"]),"source":os.environ["GITHUB_SHA"],"certificateSha256":os.environ["TRI_WAR_CERT"],"sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"bytes":p.stat().st_size,"download":f"https://github.com/{os.environ['GITHUB_REPOSITORY']}/releases/download/three-act-war-latest/{p.name}"}
(p.parent/"latest.json").write_text(json.dumps(data,indent=2)+"\n")
PY

notes="삼막전쟁 Android 테스트 자동 빌드
source=$GITHUB_SHA
versionCode=$GITHUB_RUN_NUMBER
certificateSha256=$cert

동일 앱 패키지 및 고정 테스트 서명으로 기존 설치 위에 업데이트 가능.
새 APK를 다운로드하여 설치하십시오. 삭제하거나 저장 데이터를 초기화할 필요 없음.
개발 중인 미리보기이며 스토어/상용 배포가 아님."
error_file="$RUNNER_TEMP/three-act-war-release-error.txt"
if prior_body=$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag" --jq '.body // ""' 2>"$error_file"); then
  # Reject unknown, older, diverged, lower version, or differently signed replacement.
  prior_sha=$(sed -nE 's/^source=([0-9a-f]{40})$/\1/p' <<< "$prior_body")
  prior_run=$(sed -nE 's/^versionCode=([1-9][0-9]*)$/\1/p' <<< "$prior_body")
  prior_cert=$(sed -nE 's/^certificateSha256=([0-9a-f]{64})$/\1/p' <<< "$prior_body")
  [[ "$prior_sha" =~ ^[0-9a-f]{40}$ && "$prior_run" =~ ^[1-9][0-9]*$ && "$prior_cert" =~ ^[0-9a-f]{64}$ ]] || { echo "TRIWAR_RELEASE_METADATA_UNKNOWN"; exit 1; }
  test "$prior_cert" = "$cert" || { echo "TRIWAR_SIGNER_CHANGED_RELEASE_BLOCKED"; exit 1; }
  relation=$(gh api "repos/$GITHUB_REPOSITORY/compare/$prior_sha...$GITHUB_SHA" --jq '.status')
  case "$relation" in
    behind) echo "TRIWAR_OLDER_SOURCE_SKIPPED"; exit 0 ;;
    ahead|identical) ;;
    *) echo "TRIWAR_DIVERGED_SOURCE_BLOCKED"; exit 1 ;;
  esac
  if [ "$GITHUB_RUN_NUMBER" -lt "$prior_run" ] || { [ "$relation" = ahead ] && [ "$GITHUB_RUN_NUMBER" -eq "$prior_run" ]; }; then
    echo "TRIWAR_OLDER_VERSION_SKIPPED"; exit 0
  fi
  # The existing shared Sea Ledger publisher stages and verifies bytes before replacing names,
  # reconciles exact asset IDs, and rolls back on failed promotion. Scope is this tag only.
  python3 godot-games/sea-ledger/tools/publish_preview_assets.py --repo "$GITHUB_REPOSITORY" --tag "$tag" --expected-body "$prior_body" --run-id "$GITHUB_RUN_ID" --run-attempt "$GITHUB_RUN_ATTEMPT" "$dist/$apk" "$dist/$apk.sha256" "$dist/latest.json"
  gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --title "삼막전쟁 Android 테스트 ($GITHUB_RUN_NUMBER)" --notes "$notes" --prerelease --latest=false
elif grep -q 'HTTP 404' "$error_file"; then
  # No previously published app: create the prerelease only with the complete verified package.
  gh release create "$tag" --repo "$GITHUB_REPOSITORY" --target "$GITHUB_SHA" --prerelease --latest=false --title "삼막전쟁 Android 테스트 ($GITHUB_RUN_NUMBER)" --notes "$notes" "$dist/$apk" "$dist/$apk.sha256" "$dist/latest.json"
else
  echo "TRIWAR_RELEASE_LOOKUP_FAILED"; exit 1
fi
gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag" > "$RUNNER_TEMP/three-act-war-release.json"
export TRI_WAR_RELEASE_JSON="$RUNNER_TEMP/three-act-war-release.json"
python3 - <<'PY'
import hashlib,json,os,pathlib
release=json.loads(pathlib.Path(os.environ["TRI_WAR_RELEASE_JSON"]).read_text())
assert release["tag_name"]=="three-act-war-latest" and release["prerelease"] and not release["draft"]
assert "source="+os.environ["GITHUB_SHA"] in release["body"].splitlines()
assert "versionCode="+os.environ["GITHUB_RUN_NUMBER"] in release["body"].splitlines()
assert "certificateSha256="+os.environ["TRI_WAR_CERT"] in release["body"].splitlines()
assets={a["name"]:a for a in release["assets"]}
for file in pathlib.Path(os.environ["TRI_WAR_DIST"]).iterdir():
 a=assets[file.name]
 assert a["state"]=="uploaded" and a["size"]==file.stat().st_size and a["digest"]=="sha256:"+hashlib.sha256(file.read_bytes()).hexdigest(),file.name
print("TRIWAR_PREVIEW_VERIFIED",release["html_url"])
PY
printf '[APK 다운로드](https://github.com/%s/releases/download/%s/%s)\n' "$GITHUB_REPOSITORY" "$tag" "$apk" >> "$GITHUB_STEP_SUMMARY"

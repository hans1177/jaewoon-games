#!/usr/bin/env python3
"""Optional exact public release capture manifest; no duplicate screenshots or Actions artifacts."""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess

REPO = "hans1177/jaewoon-games"
TAG = "sea-ledger-latest"
MANIFEST = "sea-ledger-review-manifest-v1.json"
SCHEMA = "sea-ledger-published-capture-v1"
BOARD = "20742"
MAX_IMAGE = 5 * 1024 * 1024
MAX_TOTAL = 12 * 1024 * 1024
MAX_MANIFEST = 32 * 1024
ALLOW = {"pc_ko.png", "phone_ko.png", "port_ko.png", "village_ko.png",
         "village_phone_ko.png", "village_en.png", "folk_ko.png", "captain_ko.png",
         "captain_face_ko.png", "beast_ko.png", *(f"line{i}.png" for i in range(1, 6))}
PHONE = {"phone_ko.png", "village_phone_ko.png"}

class Hold(Exception):
    pass

def require(b, message):
    if not b:
        raise Hold(message)

def sha(b):
    return hashlib.sha256(b).hexdigest()

def identity(source, run_id, attempt):
    require(isinstance(source, str) and bool(re.fullmatch(r"[0-9a-f]{40}", source)), "invalid source SHA")
    require(str(run_id).isdigit() and int(run_id) > 0, "invalid run ID")
    require(str(attempt).isdigit() and int(attempt) > 0, "invalid attempt")
    return source, int(run_id), int(attempt)

def needed(config):
    cfg = json.loads(Path(config).read_text())
    require(cfg.get("model", {}).get("paid") is False, "paid model disabled")
    names = {"pc_ko.png", "phone_ko.png"}
    names.update(d["image"] for d in cfg["departments"])
    if cfg.get("writing"):
        names.add(cfg["writing"]["image"])
    require(names == ALLOW, "capture config changed; manual review required")
    return sorted(names)

def image_check(name, b):
    require(0 < len(b) <= MAX_IMAGE, "image exceeds budget")
    require(len(b) >= 33 and b[:8] == b"\x89PNG\r\n\x1a\n" and b[12:16] == b"IHDR",
            "invalid PNG header")
    w, h = struct.unpack(">II", b[16:24])
    expected = (800, 360) if name in PHONE else (1280, 720)
    require((0 < w <= 4096 and 0 < h <= 4096) if name.startswith("line") else (w, h) == expected,
            "capture size mismatch")
    return {"sha256": sha(b), "bytes": len(b), "width": w, "height": h}

def digest(records):
    # Same bytes/source deduplicate even if an identical capture is re-uploaded under a new asset ID.
    payload = {n: {k: v for k, v in row.items() if k != "asset_id"} for n, row in records.items()}
    return sha(json.dumps(payload, sort_keys=True, separators=(",", ":")).encode())

def gh(path, raw=False):
    argv = ["gh", "api"]
    if raw:
        argv += ["-H", "Accept: application/octet-stream"]
    r = subprocess.run(argv + [path], check=True, capture_output=True, timeout=90)
    return r.stdout if raw else json.loads(r.stdout)

def public_repo():
    require(os.environ.get("GITHUB_REPOSITORY") == REPO, "wrong repository")
    repo = gh(f"repos/{REPO}")
    require(repo.get("private") is False and repo.get("full_name") == REPO, "public repository only")

def snapshot(wanted=None):
    # The legacy preview tag is a stable alias and may fail to move during publication.
    # Bind the exact alias object for race detection, not as the build source identity.
    ref = gh(f"repos/{REPO}/git/ref/tags/{TAG}")["object"]
    require(ref.get("type") in {"commit", "tag"} and isinstance(ref.get("sha"), str) and
            bool(re.fullmatch(r"[0-9a-f]{40}", ref["sha"])), "invalid preview alias object")
    alias_ref = {"type": ref["type"], "sha": ref["sha"]}
    release = gh(f"repos/{REPO}/releases/tags/{TAG}")
    require(release.get("tag_name") == TAG and release.get("draft") is False and release.get("prerelease") is True,
            "wrong preview release")
    prefixes = re.findall(r"소스 ([0-9a-f]{12})(?=\s|$)", release.get("body") or "")
    require(len(prefixes) == 1, "release notes lack unique build source")
    prefix = prefixes[0]
    require((release.get("name") or "").endswith(f"({prefix[:7]})"),
            "release title/notes source mismatch")
    require(gh(f"repos/{REPO}/git/ref/tags/{TAG}")["object"] == ref, "release alias changed in flight")
    wanted = ALLOW | {MANIFEST} if wanted is None else set(wanted)
    assets = {}
    for asset in release.get("assets", []):
        n = asset.get("name")
        if n not in wanted:
            continue
        require(n not in assets and asset.get("state") == "uploaded" and str(asset.get("id")).isdigit(),
                "ambiguous or incomplete public asset")
        d = asset.get("digest")
        # No fallback to mutable filename URLs or unchecked digest.
        require(isinstance(d, str) and bool(re.fullmatch(r"sha256:[0-9a-f]{64}", d)),
                "release asset SHA256 metadata missing")
        assets[n] = {"id": int(asset["id"]), "sha256": d[7:], "bytes": int(asset["size"])}
    return {"source_prefix": prefix, "alias_ref": alias_ref, "release_id": int(release["id"]), "assets": assets}

def asset_bytes(asset, max_bytes):
    require(0 < asset["bytes"] <= max_bytes, "public asset budget exceeded")
    b = gh(f"repos/{REPO}/releases/assets/{asset['id']}", raw=True)
    require(len(b) == asset["bytes"] and sha(b) == asset["sha256"], "public asset ID or hash changed")
    return b

def matches_manifest(s, m):
    require((s["source_prefix"], s["release_id"], s["alias_ref"]) ==
            (m["source_sha"][:12], m["release_id"], m["alias_ref"]), "manifest source/alias no longer matches release")
    for name, row in m["images"].items():
        require(s["assets"].get(name) == {"id": row["asset_id"], "sha256": row["sha256"], "bytes": row["bytes"]},
                "capture asset ID or digest changed")

def prepare(shots, config, output, source, run_id, attempt):
    """Only after the existing successful public screenshot upload; write tiny manifest, never photos."""
    source, run_id, attempt = identity(source, run_id, attempt)
    public_repo()
    s = snapshot()
    require(s["source_prefix"] == source[:12], "release title/notes do not match this build")
    names = needed(config)
    shots, output = Path(shots), Path(output)
    require(output.name == MANIFEST and not output.exists(), "manifest destination invalid")
    records = {}
    for name in names:
        path = shots / name
        require(path.is_file() and not path.is_symlink(), "missing required public capture: " + name)
        row = image_check(name, path.read_bytes())
        asset = s["assets"].get(name, {})
        require(asset.get("sha256") == row["sha256"] and asset.get("bytes") == row["bytes"],
                "public asset bytes do not match local capture")
        row["asset_id"] = asset["id"]
        records[name] = row
    require(sum(v["bytes"] for v in records.values()) <= MAX_TOTAL, "capture budget exceeded")
    manifest = {"schema": SCHEMA, "source_sha": source, "run_id": run_id, "run_attempt": attempt,
                "release_id": s["release_id"], "alias_ref": s["alias_ref"], "capture_kind": "public-demo-only", "images": records,
                "payload_sha256": digest(records)}
    matches_manifest(snapshot(), manifest)
    data = (json.dumps(manifest, indent=2, sort_keys=True) + "\n").encode()
    require(len(data) <= MAX_MANIFEST, "manifest budget exceeded")
    output.write_bytes(data)
    return manifest

def publish_manifest(shots, config, output, source, run_id, attempt):
    m = prepare(shots, config, output, source, run_id, attempt)
    # Add only a tiny receipt to the existing public preview; no duplicate image upload.
    subprocess.run(["gh", "release", "upload", TAG, "--repo", REPO, "--clobber", str(output)],
                   check=True, timeout=60)
    s = snapshot()
    matches_manifest(s, m)
    a = s["assets"].get(MANIFEST, {})
    require(a.get("sha256") == sha(Path(output).read_bytes()), "manifest changed after upload")
    print("REVIEW_MANIFEST_PUBLISHED", source, run_id, attempt, len(m["images"]))

def published(jobs):
    for job in jobs.get("jobs", []):
        if job.get("name") != "build":
            continue
        success = {s.get("name") for s in job.get("steps", []) if s.get("conclusion") == "success"}
        if {"Publish preview release", "Capture real screens (PC and phone)",
            "Publish exact AI review capture manifest"} <= success:
            return True
    return False

def parse_manifest(b, config, s):
    require(len(b) <= MAX_MANIFEST, "manifest budget exceeded")
    m = json.loads(b)
    identity(m["source_sha"], m["run_id"], m["run_attempt"])
    require(m.get("schema") == SCHEMA and m.get("capture_kind") == "public-demo-only", "invalid manifest")
    require(set(m["images"]) == set(needed(config)), "manifest coverage mismatch")
    require(all(0 < v["bytes"] <= MAX_IMAGE for v in m["images"].values()) and
            sum(v["bytes"] for v in m["images"].values()) <= MAX_TOTAL, "capture budget exceeded")
    require(digest(m["images"]) == m.get("payload_sha256"), "manifest payload hash mismatch")
    matches_manifest(s, m)
    return m

def marker(m):
    return f"<!-- sea-ledger-review-v1:{m['source_sha']}:{m['payload_sha256']} -->"

def comment_seen(m):
    since = (dt.datetime.now(dt.timezone.utc) - dt.timedelta(days=7)).isoformat(timespec="seconds").replace("+00:00", "Z")
    path = f"repos/{REPO}/issues/{BOARD}/comments?per_page=100&since={since}"
    r = subprocess.run(["gh", "api", "--paginate", "--slurp", path], check=True,
                       capture_output=True, timeout=90)
    pages = json.loads(r.stdout)
    return any(marker(m) in (c.get("body") or "") and c.get("user", {}).get("login") == "github-actions[bot]"
               for page in pages for c in page)

def select(config, output):
    public_repo()
    s = snapshot()
    require(MANIFEST in s["assets"], "no complete exact public release manifest")
    manifest_asset = s["assets"][MANIFEST]
    b = asset_bytes(manifest_asset, MAX_MANIFEST)
    m = parse_manifest(b, config, s)
    source, run_id, attempt = identity(m["source_sha"], m["run_id"], m["run_attempt"])
    run = gh(f"repos/{REPO}/actions/runs/{run_id}")
    require(run.get("head_sha") == source and run.get("head_branch") == "main" and
            run.get("event") in {"push", "workflow_dispatch"} and
            (run.get("head_repository") or {}).get("full_name") == REPO and
            run.get("workflow_id") == gh(f"repos/{REPO}/actions/workflows/sea-ledger-build.yml").get("id"),
            "manifest run is not the exact trusted build")
    require(published(gh(f"repos/{REPO}/actions/runs/{run_id}/attempts/{attempt}/jobs?per_page=100")),
            "exact run publication, capture or receipt step unverified")
    if comment_seen(m):
        raise Hold("exact capture already reviewed")
    raw = {}
    for name, row in m["images"].items():
        data = asset_bytes(s["assets"][name], MAX_IMAGE)
        require(image_check(name, data) == {k:v for k,v in row.items() if k != "asset_id"}, "capture dimensions/hash mismatch")
        raw[name] = data
    # Clobber or tag move at any time during retrieval -> HOLD, no external model input.
    require(snapshot() == s, "release changed during capture download")
    out = Path(output)
    require(not out.exists(), "review destination exists")
    out.mkdir(parents=True)
    for n, data in raw.items():
        (out / n).write_bytes(data)
    (out / "manifest.json").write_bytes(b)
    (out / "selection.json").write_text(json.dumps(s, indent=2) + "\n")
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as f:
        f.write("ready=true\n")
    with Path(os.environ["GITHUB_ENV"]).open("a") as f:
        f.write(f"AI_REVIEW_SOURCE_SHA={source}\nAI_REVIEW_SOURCE_URL=https://github.com/{REPO}/actions/runs/{run_id}\n")
    print("REVIEW_EXACT_CAPTURE", source, run_id, attempt, m["payload_sha256"], len(raw))

def post(manifest_path, review_path):
    public_repo()
    manifest_path = Path(manifest_path)
    m = json.loads(manifest_path.read_text())
    s = json.loads((manifest_path.parent / "selection.json").read_text())
    source, run, attempt = identity(m["source_sha"], m["run_id"], m["run_attempt"])
    require(m.get("schema") == SCHEMA and re.fullmatch(r"[0-9a-f]{64}", m["payload_sha256"]), "invalid receipt")
    require(source == os.environ.get("AI_REVIEW_SOURCE_SHA"), "review source mismatch")
    require(snapshot() == s, "release changed while AI reviewed")
    require(sha(manifest_path.read_bytes()) == s["assets"][MANIFEST]["sha256"], "local manifest integrity changed")
    matches_manifest(s, m)
    if comment_seen(m):
        raise Hold("exact capture already reviewed")
    report = Path(review_path).read_text().strip()
    require(0 < len(report) <= 60000, "empty or oversized review")
    report = report.replace("@", "@\u200b").replace("<!--", "&lt;!--")
    body = marker(m) + f"\n정확한 원본: `{source}` · [촬영 실행](https://github.com/{REPO}/actions/runs/{run}) · 시도 {attempt} · 기존 미리보기 별칭: `{m['alias_ref']['sha'][:12]}` (촬영 소스 식별용 아님)\n\n" + report
    subprocess.run(["gh", "api", f"repos/{REPO}/issues/{BOARD}/comments", "-f", "body=" + body,
                    "-q", ".html_url"], check=True, timeout=60)
    print("REVIEW_POSTED", source, m["payload_sha256"])

def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest="mode", required=True)
    x = sub.add_parser("publish-manifest")
    for name in ("shots", "config", "output", "source", "run-id", "attempt"):
        x.add_argument("--" + name, required=True)
    x = sub.add_parser("select")
    x.add_argument("--config", required=True)
    x.add_argument("--output", required=True)
    x = sub.add_parser("post")
    x.add_argument("--manifest", required=True)
    x.add_argument("--review", required=True)
    a = p.parse_args()
    try:
        if a.mode == "publish-manifest":
            publish_manifest(a.shots, a.config, a.output, a.source, a.run_id, a.attempt)
        elif a.mode == "select":
            select(a.config, a.output)
        else:
            post(a.manifest, a.review)
    except (Hold, OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as e:
        print("REVIEW_HOLD", str(e) if isinstance(e, Hold) else type(e).__name__)
        # Optional manifest must fail as a step so selection never claims a failed receipt as successful.
        return 3 if a.mode == "publish-manifest" else 0
    return 0

if __name__ == "__main__":
    raise SystemExit(main())

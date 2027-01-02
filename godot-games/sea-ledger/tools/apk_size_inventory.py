"""Read ZIP central directory and bounded matching texture entries only. Never modify the APK or resources."""
import argparse
import collections
import hashlib
import json
import re
import subprocess
import zipfile
from pathlib import Path

DUPLICATE_READ_CAP = 128 * 1024 * 1024

def duplicate_texture_payloads(archive, entries, cap=DUPLICATE_READ_CAP):
    """Exact encoded resource byte equality, not visual similarity or a deletion
    plan. CRC/length only prefilters; SHA256 is computed from every compared
    uncompressed ZIP entry under a bounded read budget. Paths remain distinct.
    """
    buckets = collections.defaultdict(list)
    for item in entries:
        if item.filename.startswith("assets/.godot/imported/") and item.filename.endswith(".ctex") and item.file_size > 0:
            buckets[(item.file_size, item.CRC)].append(item)
    possible = [rows for rows in buckets.values() if len(rows) > 1]
    possible.sort(key=lambda rows: (-sum(x.compress_size for x in rows), rows[0].filename))
    used = skipped = compared = 0
    duplicates = []
    for rows in possible:
        total = sum(row.file_size for row in rows)
        if used + total > cap:
            skipped += 1
            continue
        same = collections.defaultdict(list)
        for row in rows:
            digest = hashlib.sha256()
            read = 0
            with archive.open(row) as stream:
                while chunk := stream.read(1024 * 1024):
                    read += len(chunk)
                    if read > row.file_size:
                        raise ValueError("texture entry length changed")
                    digest.update(chunk)
            if read != row.file_size:
                raise ValueError("texture entry length changed")
            used += read
            same[digest.hexdigest()].append(row)
        compared += 1
        for digest, matches in same.items():
            if len(matches) < 2:
                continue
            compressed = sum(x.compress_size for x in matches)
            duplicates.append({
                "sha256": digest, "copies": len(matches),
                "payload_bytes_beyond_one_smallest_entry": compressed - min(x.compress_size for x in matches),
                "paths": sorted(x.filename for x in matches)[:5],
            })
    duplicates.sort(key=lambda row: (-row["payload_bytes_beyond_one_smallest_entry"], row["sha256"]))
    return {
        "read_uncompressed_bytes": used, "read_cap_bytes": cap,
        "candidate_buckets": len(possible), "compared_buckets": compared, "skipped_buckets": skipped,
        "verified_duplicate_groups": len(duplicates),
        "verified_duplicate_entries": sum(row["copies"] - 1 for row in duplicates),
        "payload_bytes_beyond_one_smallest_entry": sum(row["payload_bytes_beyond_one_smallest_entry"] for row in duplicates),
        "largest_groups": duplicates[:10],
    }

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--project", type=Path, required=True)
    p.add_argument("--apk", type=Path, required=True)
    p.add_argument("--shared", type=Path)
    a = p.parse_args()
    imports = collections.defaultdict(set)
    for sidecar in (a.project / "assets").rglob("*.import"):
        value = sidecar.read_text(encoding="utf-8", errors="replace")
        source = re.search(r'^source_file="(res://[^"]+)"', value, re.M)
        if source:
            for target in re.findall(r'"(res://\.godot/imported/[^"]+)"', value):
                imports[target].add(source.group(1))
    scope = subprocess.run(["git", "grep", "-l", "-F", "assets/shared", "HEAD", "--",
                            "scripts", "scenes"], cwd=a.project, capture_output=True, text=True)
    expected = {"good_icon.gd", "model_view.gd", "main.gd", "cinema.gd", "asset_review.gd"}
    # Exact known consumer file paths; do not infer candidates on scope drift.
    actual = {Path(line.removeprefix("HEAD:")).name for line in scope.stdout.splitlines()}
    audit = {}
    if a.shared and a.shared.is_file():
        audit = json.loads(a.shared.read_text())
    valid = (scope.returncode == 0 and actual == expected and
             len(scope.stdout.splitlines()) == len(expected) and audit.get("schema") == 1 and audit.get("ready"))
    candidates = set(audit.get("candidate_paths", [])) if valid else set()
    groups = collections.Counter()
    formats = collections.defaultdict(collections.Counter)
    duplicates = {}
    candidate_bytes = 0
    candidate_seen = set()
    with zipfile.ZipFile(a.apk) as z:
        entries = z.infolist()
        for item in entries:
            path = item.filename
            source = ""
            if path.startswith("assets/"):
                rel = path[len("assets/"):]
                lookup = imports.get("res://" + rel, set())
                if len(lookup) == 1:
                    source = next(iter(lookup))
                elif rel.startswith("assets/"):
                    source = "res://" + rel
                    for suffix in (".import", ".remap"):
                        source = source.removesuffix(suffix)
            if source.startswith("res://assets/"):
                parts = source.removeprefix("res://").split("/")
                group = "/".join(parts[:3] if parts[1] == "shared" else parts[:2])
            elif path.startswith("assets/.godot/imported/"):
                group = "unmapped imports"
            elif path.startswith("lib/"):
                group = "/".join(path.split("/")[:2])
            else:
                group = path.split("/")[0]
            groups[group] += item.compress_size
            extension = Path(path).suffix.lower()
            formats[group][extension if extension in ('.scn', '.ctex') else 'other'] += item.compress_size
            if source in candidates:
                candidate_bytes += item.compress_size
                candidate_seen.add(source)
        try:
            duplicates = duplicate_texture_payloads(z, entries)
        except (OSError, ValueError, RuntimeError, NotImplementedError, zipfile.BadZipFile) as exc:
            duplicates = {"status": "unavailable", "reason_type": type(exc).__name__}
    payload = sum(x.compress_size for x in entries)
    print("### Android package inventory (actual ZIP compressed bytes)")
    print(f"APK: {a.apk.stat().st_size:,} B; entries: {len(entries):,}; "
          f"entry data: {payload:,} B; headers/signing/other overhead: {a.apk.stat().st_size-payload:,} B")
    print("\n| Group | Compressed bytes | Imported scenes | Imported textures | Other |\n|---|---:|---:|---:|---:|")
    for group, n in groups.most_common(30):
        kinds = formats[group]
        print(f"| {group} | {n:,} | {kinds['.scn']:,} | {kinds['.ctex']:,} | {kinds['other']:,} |")
    print("\nLargest entries:", ", ".join(f"{x.filename} ({x.compress_size:,} B)" for x in sorted(entries,key=lambda x:x.compress_size,reverse=True)[:12]))
    print(f"\nShared runtime audit: {json.dumps({k:v for k,v in audit.items() if k != 'candidate_paths'}, ensure_ascii=False)}")
    print(f"Known consumer scope: {valid}; paths in source: {sorted(actual)}")
    if valid:
        print(f"Potential unused generated shared models: {len(candidates)}; "
              f"mapped model entries: {len(candidate_seen)}; {candidate_bytes:,} compressed bytes. "
              "Not a proven APK reduction; dependent textures and opaque payloads are not attributed.")
    else:
        print("Candidate estimate withheld: native imports or known consumer scope not proven.")
    print("\nExact duplicate texture payload audit:", json.dumps(duplicates, ensure_ascii=False))
    print("Duplicate payload bytes are descriptive only; all distinct resource paths remain. "
          "A reference-preserving deduplication would require separate proof. Not an APK savings estimate.")
    print("No resources removed or export filters changed.")

if __name__ == "__main__":
    main()

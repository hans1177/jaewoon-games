"""Read ZIP central directory only. This diagnostic never modifies the APK or resources."""
import argparse
import collections
import json
import re
import subprocess
import zipfile
from pathlib import Path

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
            if source in candidates:
                candidate_bytes += item.compress_size
                candidate_seen.add(source)
    payload = sum(x.compress_size for x in entries)
    print("### Android package inventory (actual ZIP compressed bytes)")
    print(f"APK: {a.apk.stat().st_size:,} B; entries: {len(entries):,}; "
          f"entry data: {payload:,} B; headers/signing/other overhead: {a.apk.stat().st_size-payload:,} B")
    print("\n| Group | Compressed bytes |\n|---|---:|")
    for group, n in groups.most_common(30):
        print(f"| {group} | {n:,} |")
    print("\nLargest entries:", ", ".join(f"{x.filename} ({x.compress_size:,} B)" for x in sorted(entries,key=lambda x:x.compress_size,reverse=True)[:12]))
    print(f"\nShared runtime audit: {json.dumps({k:v for k,v in audit.items() if k != 'candidate_paths'}, ensure_ascii=False)}")
    print(f"Known consumer scope: {valid}; paths in source: {sorted(actual)}")
    if valid:
        print(f"Potential unused generated shared models: {len(candidates)}; "
              f"mapped model entries: {len(candidate_seen)}; {candidate_bytes:,} compressed bytes. "
              "Not a proven APK reduction; dependent textures and opaque payloads are not attributed.")
    else:
        print("Candidate estimate withheld: native imports or known consumer scope not proven.")
    print("No resources removed or export filters changed.")

if __name__ == "__main__":
    main()

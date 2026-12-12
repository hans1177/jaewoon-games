"""Reproduce the 108-part material rollout from tracked originals or a verified local cache.
Writes candidate GLBs and results only; this tool never uploads or changes the current registry.
"""
import argparse
import hashlib
import json
from pathlib import Path
from upgrade import upgrade

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--original-cache", type=Path)
    args = parser.parse_args()
    here = Path(__file__).resolve().parent
    assets = next(parent / "assets" for parent in here.parents if (parent / "assets-registered.json").is_file())
    rows = json.loads((here / "rollout.json").read_text())["rows"]
    if len(rows) != 108 or len({row["file"] for row in rows}) != 108:
        raise ValueError("Unexpected material rollout scope")
    args.output.mkdir(parents=True, exist_ok=False)
    results = []
    for row in rows:
        file = row["file"]
        src = assets / row["input"] if row.get("input") else None
        fallback = args.original_cache / file if args.original_cache else None
        if not src or not src.is_file() or digest(src) != row["source_sha256"]:
            src = fallback
        state = "SOURCE_MISSING_OR_CHANGED"
        if src and src.is_file() and digest(src) == row["source_sha256"]:
            result = upgrade(src, args.output)
            if not result or result["output_sha256"] != row["output_sha256"]:
                (args.output / file).unlink(missing_ok=True)
                state = "REBUILD_HASH_MISMATCH"
            else:
                state = "EXACT_CANDIDATE"
        results.append({"file": file, "assetKey": row.get("assetKey"), "status": state,
                        "registrationPlanStatus": row["status"]})
    (args.output / "rollout-results.json").write_text(json.dumps(results, indent=2) + "\n")
    exact = sum(row["status"] == "EXACT_CANDIDATE" for row in results)
    print(f"{exact}/{len(rows)} exact rebuild candidates; no upload performed")
    return 0 if exact == len(rows) else 1

if __name__ == "__main__":
    raise SystemExit(main())

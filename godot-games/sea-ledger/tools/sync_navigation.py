#!/usr/bin/env python3
"""Materialize navigation data with the existing canonical Luau exporter.

From an updated, committed checkout:
  python godot-games/sea-ledger/tools/sync_navigation.py
  python godot-games/sea-ledger/tools/sync_navigation.py --write

Default: preview only. Requires Git and the Luau CLI on PATH (or --luau PATH).
Only the six sea_routes_N.json files and port_eras_1517.json can change.
Sources and provenance are pinned to local HEAD; no network or game saves.
"""
import argparse
import itertools
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


SHARED = "roblox-games/mare-essentia/src/ReplicatedStorage/Shared"
GAME = "godot-games/sea-ledger"
EXPORTER = f"{GAME}/tools/export_data.luau"
PORTS_JSON = f"{GAME}/data/ports.json"
ERA_FILE = "port_eras_1517.json"
ROUTE_LABELS = tuple(f"SEA_ROUTES_{i}" for i in range(1, 7))
ERA_LABEL = "PORT_ERAS_1517"
META_LABEL = "NAVIGATION_META"
SOURCE_MODULES = (
    "Ports", "Ships", "TradeMath", "ProductionChains", "PortEras",
    *(f"SeaRoutes{i}" for i in range(1, 7)),
)
META_SOURCES = {
    **{label: [f"{SHARED}/SeaRoutes{i}.luau"]
       for i, label in enumerate(ROUTE_LABELS, 1)},
    ERA_LABEL: [f"{SHARED}/Ports.luau", f"{SHARED}/PortEras.luau"],
}
DECODER = f"{SHARED}/SeaRoutes.luau"
PORT_ID = re.compile(r"[a-z0-9_]+", re.ASCII)
ENCODED = re.compile(r"-?[0-9]+(?:,-?[0-9]+)+", re.ASCII)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def no_duplicates(items):
    result = {}
    for key, value in items:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def no_constant(value):
    raise ValueError(f"Invalid JSON constant: {value}")


def parse_json(text):
    return json.loads(text, object_pairs_hook=no_duplicates, parse_constant=no_constant)


def git(repo, *args):
    return subprocess.run(
        ["git", "-C", str(repo), *args], check=True, capture_output=True, timeout=30
    ).stdout


def source(repo, commit, path):
    return git(repo, "show", f"{commit}:{path}")


def blob_sha(repo, commit, path):
    return git(repo, "rev-parse", f"{commit}:{path}").decode("ascii").strip()


def stage_modules(repo, commit, stage):
    (stage / "export_data.luau").write_bytes(source(repo, commit, EXPORTER))
    for module in SOURCE_MODULES:
        text = source(repo, commit, f"{SHARED}/{module}.luau").decode("utf-8")
        # Roblox script.Parent references are adapted only for standalone CLI
        # copies. Do not transform game code or data, or write over the originals.
        if module == "Ports":
            old = "require(script.Parent.ProductionChains)"
            require(old in text, "Ports CLI dependency changed; use original exporter setup")
            text = text.replace(old, 'require("./ProductionChains")')
        elif module == "TradeMath":
            old = "require(script.Parent.Ports)"
            require(old in text, "TradeMath CLI dependency changed; use original exporter setup")
            text = text.replace(old, 'require("./Ports")')
        (stage / f"{module}.luau").write_bytes(text.encode("utf-8"))


def run_exporter(repo, commit, luau):
    executable = shutil.which(luau)
    require(executable is not None, "Luau CLI unavailable; install/provide its existing executable")
    with tempfile.TemporaryDirectory(prefix="sea-ledger-nav-") as temp:
        stage = Path(temp)
        stage_modules(repo, commit, stage)
        run = subprocess.run(
            [os.path.abspath(executable), "export_data.luau", "-a", "--navigation"],
            cwd=stage, capture_output=True, check=True, timeout=120,
            encoding="utf-8", errors="strict",
        )
    return run.stdout


def read_records(stdout):
    # Only the documented records are interpreted. Legacy JSON is read for
    # canonical source IDs/starts, never materialized by this navigation command.
    labels = ("KEYS", "JSON", *ROUTE_LABELS, ERA_LABEL, META_LABEL)
    records = {}
    for line in stdout.splitlines():
        label, separator, payload = line.partition(" ")
        require(bool(separator) and label in labels, f"Unexpected exporter record: {label}")
        require(label not in records, f"Duplicate exporter record: {label}")
        records[label] = payload if label == "KEYS" else parse_json(payload)
    require(set(records) == set(labels), "Incomplete navigation export; update the existing exporter")
    expected_meta = {
        "format": "SEA_LEDGER_NAVIGATION_JSON_LINES",
        "schemaVersion": 1,
        "sourceFiles": META_SOURCES,
        "routeDecoderSource": DECODER,
        "sourceProvenance": "caller_supplied_commit_and_blob_shas",
    }
    require(records[META_LABEL] == expected_meta, "Unsupported navigation metadata")
    return records


def validate_navigation(records, catalog):
    legacy = records["JSON"]
    ports, nations = legacy["Ports"], legacy["Nations"]
    require(isinstance(ports, dict) and isinstance(nations, dict), "Invalid source catalog")
    require(isinstance(catalog["Ports"], dict) and isinstance(catalog["Nations"], dict),
            "Invalid existing Godot catalog")
    ids = set(ports)
    require(len(ids) >= 2 and all(PORT_ID.fullmatch(p) for p in ids), "Invalid source port IDs")
    require(ids == set(catalog["Ports"]), "Godot ports.json port IDs differ; sync catalog first")
    require(set(nations) == set(catalog["Nations"]), "Godot ports.json nation IDs differ; sync catalog first")
    for nation, definition in nations.items():
        require(definition["startPort"] == catalog["Nations"][nation]["startPort"],
                f"Godot ports.json start differs: {nation}; sync catalog first")

    expected_pairs = {f"{a}>{b}" for a, b in itertools.combinations(sorted(ids), 2)}
    seen = set()
    for label in ROUTE_LABELS:
        routes = records[label]
        require(isinstance(routes, dict) and bool(routes), f"Invalid route map: {label}")
        for key, encoded in routes.items():
            require(key in expected_pairs and key not in seen, f"Unexpected/duplicate route: {key}")
            require(isinstance(encoded, str) and ENCODED.fullmatch(encoded)
                    and len(encoded.split(",")) % 2 == 0, f"Invalid encoded waypoint pairs: {key}")
            seen.add(key)
    require(seen == expected_pairs, "Canonical route pair set is incomplete")

    era = records[ERA_LABEL]
    require(isinstance(era, dict) and set(era) == {
        "schemaVersion", "referenceYear", "startFallback", "ports", "nationStartsAt1517"
    }, "Unexpected era fields")
    require(type(era["schemaVersion"]) is int and era["schemaVersion"] == 1
            and type(era["referenceYear"]) is int and era["referenceYear"] == 1517,
            "Unsupported era schema/year")
    era_ports, fallback, starts = era["ports"], era["startFallback"], era["nationStartsAt1517"]
    require(isinstance(era_ports, dict) and set(era_ports) == ids, "Era port IDs differ")
    require(isinstance(fallback, dict), "Invalid start fallback object")
    require(isinstance(starts, dict) and set(starts) == set(nations), "Era nation IDs differ")
    for pid, row in era_ports.items():
        require(isinstance(row, dict) and set(row) == {"sinceYear", "openAt1517"}, f"Invalid era row: {pid}")
        since = row["sinceYear"]
        require(since is None or type(since) is int, f"Invalid era date: {pid}")
        require(type(row["openAt1517"]) is bool and row["openAt1517"] == (
            since is None or since <= 1517), f"Era open rule differs: {pid}")
    for pid, target in fallback.items():
        require(isinstance(target, str) and pid in ids and target in ids, f"Unknown fallback port: {pid}")
    for nation, definition in nations.items():
        configured = definition["startPort"]
        require(configured in ids, f"Unknown configured start: {nation}")
        effective = configured if era_ports[configured]["openAt1517"] else fallback.get(configured, configured)
        require(starts[nation] == {"configuredPort": configured, "effectivePort": effective},
                f"Era start differs: {nation}")
    return len(ids), len(seen)


def existing_file(path):
    require(not path.is_symlink() and (not path.exists() or path.is_file()),
            f"Output is not a regular file: {path.name}")
    return path.read_bytes() if path.exists() else None


def prepare_outputs(repo, commit, data_dir, records):
    # Validate / read ALL destination files before staging any writes.
    all_names = [f"sea_routes_{i}.json" for i in range(1, 7)] + [ERA_FILE]
    old = {name: existing_file(data_dir / name) for name in all_names}
    output = {}
    for i, label in enumerate(ROUTE_LABELS, 1):
        name = f"sea_routes_{i}.json"
        new = records[label]
        # The current format is compact sorted JSON and a single newline.
        output[name] = (json.dumps(new, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n").encode("utf-8")
        if old[name] is not None and parse_json(old[name]) == new:
            output[name] = old[name]

    require(old[ERA_FILE] is not None, "Existing era document required to preserve explanatory semantics")
    before = parse_json(old[ERA_FILE])
    require(isinstance(before, dict), "Invalid existing era document")
    require(isinstance(before.get("semantics"), dict), "Existing era semantics must be preserved")
    wanted_source = {
        "commit": commit,
        "portEras": {"path": f"{SHARED}/PortEras.luau", "blobSha": blob_sha(repo, commit, f"{SHARED}/PortEras.luau")},
        "portsSource": {"path": f"{SHARED}/Ports.luau", "blobSha": blob_sha(repo, commit, f"{SHARED}/Ports.luau")},
        "exportedPorts": {"path": PORTS_JSON, "blobSha": blob_sha(repo, commit, PORTS_JSON)},
    }
    prior = before.get("source", {})
    # An unrelated HEAD change must not rewrite a valid existing receipt. Reuse
    # prior commit only if exact source blobs AND its committed paths match.
    if (before == parse_json(source(repo, commit, f"{GAME}/data/{ERA_FILE}"))
            and isinstance(prior, dict) and all(prior.get(key) == wanted_source[key]
                                               for key in ("portEras", "portsSource", "exportedPorts"))):
        prior_commit = prior.get("commit")
        if isinstance(prior_commit, str) and re.fullmatch(r"[0-9a-f]{40}", prior_commit):
            try:
                if all(blob_sha(repo, prior_commit, wanted_source[key]["path"]) == wanted_source[key]["blobSha"]
                       for key in ("portEras", "portsSource", "exportedPorts")):
                    wanted_source["commit"] = prior_commit
            except subprocess.CalledProcessError:
                # Shallow clone: retain the tracked receipt with identical
                # source blob identities, rather than churn it on every sync.
                wanted_source["commit"] = prior_commit
    era = records[ERA_LABEL]
    result = {
        "schemaVersion": era["schemaVersion"], "referenceYear": era["referenceYear"],
        "source": wanted_source, "semantics": before["semantics"],
        "startFallback": era["startFallback"], "ports": era["ports"],
        "nationStartsAt1517": era["nationStartsAt1517"],
    }
    output[ERA_FILE] = old[ERA_FILE] if before == result else (
        json.dumps(result, ensure_ascii=False, indent=2) + "\n").encode("utf-8")
    return old, output


def materialize(data_dir, old, output, write):
    changed = [name for name, content in output.items() if old[name] != content]
    for name in output:
        print(f"{'CHANGE' if name in changed else 'SAME'} {name}")
    if not write or not changed:
        print(f"{'WRITE' if write else 'PREVIEW'}: {len(changed)} of {len(output)} files changed")
        return

    staged = {}
    try:
        # All byte payloads validated already; stage all on the destination
        # filesystem, then replace each atomically. There is no cross-file
        # atomic filesystem transaction; do not run concurrently with edits.
        for name in changed:
            with tempfile.NamedTemporaryFile(dir=data_dir, prefix=".nav-", delete=False) as f:
                staged[name] = Path(f.name)
                f.write(output[name])
                f.flush()
                os.fsync(f.fileno())
        for name in changed:
            require(existing_file(data_dir / name) == old[name], f"Concurrent change: {name}")
        for name in changed:
            path = data_dir / name
            if path.exists():
                os.chmod(staged[name], path.stat().st_mode & 0o777)
            os.replace(staged[name], path)
    finally:
        for path in staged.values():
            path.unlink(missing_ok=True)
    print(f"WRITE: {len(changed)} of {len(output)} files changed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="replace changed navigation files")
    parser.add_argument("--luau", default="luau", help="existing Luau CLI executable (default: luau)")
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[3]
    data_dir = repo / GAME / "data"
    try:
        require(data_dir.is_dir() and data_dir.resolve() == data_dir, "Invalid Godot data directory")
        commit = git(repo, "rev-parse", "HEAD").decode("ascii").strip()
        catalog_bytes = source(repo, commit, PORTS_JSON)
        require(parse_json(existing_file(data_dir / "ports.json")) == parse_json(catalog_bytes),
                "Commit the existing ports.json catalog before navigation sync")
        records = read_records(run_exporter(repo, commit, args.luau))
        count, pairs = validate_navigation(records, parse_json(catalog_bytes))
        old, output = prepare_outputs(repo, commit, data_dir, records)
        print(f"Source HEAD {commit}; {count} ports, {pairs} native route pairs")
        for path in (EXPORTER, DECODER, *[META_SOURCES[label][0] for label in ROUTE_LABELS],
                     *META_SOURCES[ERA_LABEL], PORTS_JSON):
            print(f"SOURCE {blob_sha(repo, commit, path)} {path}")
        materialize(data_dir, old, output, args.write)
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        parser.exit(1, f"Navigation sync stopped: {exc}\n")


if __name__ == "__main__":
    main()

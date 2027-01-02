#!/usr/bin/env python3
"""Bounded, Godot-only canonical interior staging adapter; never edits game assets."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import time

SCHEMA = "sea-ledger-vibe-interior-stage-v1"
GAME = Path("godot-games/sea-ledger")
TOOL = GAME / "tools/interiors"
PROFILES = {"lisbon_navigators": "lisbon", "antwerp_cabinet": "antwerp", "falun_mine": "stockholm"}
FIXTURE = ("interior_producer.gd", "project.godot", "stage_native.gd")
ATLAS = ("assets/env/mat_color.webp", "assets/env/mat_normal.webp")
ATLAS_SHA = ("72d59b5aa4ce352e8b6b1ba1a5ad145a8e3615a00d957ebeb8a13babed04c95c",
             "d518546ebbd22abfd3824d7a8f2f339991da0283dbeae298103c5485a5c6160a")
MAX_TIMEOUT = 300

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def canonical(data):
    return json.dumps(data, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")

def git(repo, *args):
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True, timeout=15).strip()

def committed(repo, commit, relative):
    path = repo / relative
    if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(repo):
        raise ValueError("source missing or outside checkout: " + str(relative))
    raw = path.read_bytes()
    blob = hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()
    if git(repo, "rev-parse", commit + ":" + relative.as_posix()) != blob:
        raise ValueError("source file differs from committed bytes: " + str(relative))
    return raw, sha(raw)

def source_identity(repo, commit, site, lod, atlas, style="realistic"):
    if style not in ("realistic", "cartoon"):
        raise ValueError("unsupported art style")
    files = [GAME / "data/explore.json", TOOL / "vibe_interior_stage.py", *(TOOL / name for name in FIXTURE)]
    if atlas:
        files += [GAME / name for name in ATLAS] + [GAME / "ASSET_SOURCES.md", GAME / "tools/photo_materials.py"]
    raw = {}; hashes = {}
    for p in files:
        data, digest = committed(repo, commit, p)
        raw[p.as_posix()] = data
        hashes[p.as_posix()] = digest
    catalog = json.loads(raw[(GAME / "data/explore.json").as_posix()])
    matches = [row for row in catalog["sites"] if row.get("id") == site]
    if len(matches) != 1 or matches[0].get("port") != PROFILES.get(site):
        raise ValueError("unknown, duplicated or changed canonical site")
    if atlas and tuple(hashes[(GAME / name).as_posix()] for name in ATLAS) != ATLAS_SHA:
        raise ValueError("existing atlas bytes changed; use explicit procedural mode or update reviewed recipe")
    return {"site": site, "port": matches[0]["port"], "lod": lod, "art_style": style,
            "materials": "exact_existing_atlas" if atlas else "procedural",
            "source_hashes": hashes, "site_record": matches[0]}, raw

def run_child(command, log, timeout):
    with log.open("w", encoding="utf-8") as stream:
        child = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT, text=True,
            start_new_session=os.name != "nt",
            creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0)
        try:
            code = child.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(child.pid), "/T", "/F"], stdout=stream,
                               stderr=subprocess.STDOUT, timeout=10, check=False)
            else:
                try:
                    os.killpg(child.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
            child.wait(timeout=10)
            raise ValueError("native producer timeout; owned process stopped")
    # The fixed producer prints one compact JSON line; refuse excessive/malformed output.
    if log.stat().st_size > 4 * 1024 * 1024:
        raise ValueError("unexpected oversized native producer log")
    text = log.read_text(encoding="utf-8", errors="replace")
    rows = [line.removeprefix("VIBE_INTERIOR_RECEIPT ") for line in text.splitlines()
            if line.startswith("VIBE_INTERIOR_RECEIPT ")]
    if code or len(rows) != 1 or "SCRIPT ERROR" in text or "VIBE_INTERIOR_HOLD " in text:
        raise ValueError("native producer failed; see retained local log")
    return json.loads(rows[0])

def checked_result(result, identity, lod):
    row = result["producer"]
    before = result["before"]; after = result["after"]
    if (result.get("production_activation") is not False or result.get("visual_approval") is not False
        or result.get("native_render_verified") is not False or result.get("external_dependencies") != 0
        or row.get("status") != "NATIVE_REVIEW_REQUIRED" or row.get("approved") is not False
        or row.get("gameplay_coupling") is not False
        or row.get("site") != identity["site"] or row.get("port") != identity["port"] or row.get("lod") != lod
        or row.get("art_style") != identity["art_style"]
        or row.get("route", {}).get("clear") is not True or row.get("route", {}).get("obstructed_samples") != 0
        or row.get("placement", {}).get("valid") is not True or row.get("portal_count") != 1
        or before != after or before["triangles"] != row["native_triangle_count"] or before["boxes"] != row["collision_boxes"]
        or before["standard_materials"] != row["material_batches"] or before["texture_slots"] < 1
        or before["readable_texture_slots"] != before["texture_slots"]
        or not 0 < before["triangles"] <= (16000 if lod == "mobile" else 64000)
        or result.get("collision_before") != {"wall": True, "floor": True, "door_clear": True}
        or result.get("collision_after") != result["collision_before"]
        or row.get("material_source_hashes") != (list(ATLAS_SHA) if identity["materials"] == "exact_existing_atlas" else [])):
        raise ValueError("native receipt failed exact site/geometry/physics/material identity")
    return result

def cache_read(out, key, lods, identity):
    path = out / "receipt.json"
    if path.is_symlink() or not path.is_file():
        raise ValueError("existing stage is incomplete; preserve it, do not overwrite")
    receipt = json.loads(path.read_text(encoding="utf-8"))
    if (receipt.get("schema") != SCHEMA or receipt.get("key") != key or receipt.get("production_activation") is not False
        or receipt.get("visual_approval") is not False or receipt.get("status") != "REVIEW_HOLD"):
        raise ValueError("existing stage has different identity or failed; preserve it")
    outputs = receipt.get("outputs", [])
    if sorted(o.get("lod") for o in outputs) != sorted(lods):
        raise ValueError("existing stage is missing a candidate")
    for o in outputs:
        checked_result(o["native"], identity, o["lod"])
        if o["candidate"] != o["lod"] + "_HOLD.scn":
            raise ValueError("unexpected retained candidate name")
        p = out / o["candidate"]
        if p.is_symlink() or not p.is_file() or sha(p.read_bytes()) != o["sha256"]:
            raise ValueError("retained candidate hash changed; no overwrite")
    return receipt

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[4])
    p.add_argument("--site", choices=sorted(PROFILES), required=True)
    p.add_argument("--lod", choices=["both", "pc", "mobile"], default="both")
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--godot", default="godot")
    p.add_argument("--atlas", action="store_true")
    p.add_argument("--style", choices=["realistic", "cartoon"], default="realistic")
    p.add_argument("--timeout", type=int, default=120)
    a = p.parse_args()
    repo = a.repo.resolve(); out = a.out.resolve()
    if out.is_relative_to(repo) or out == repo.parent or not 1 <= a.timeout <= MAX_TIMEOUT:
        raise SystemExit("HOLD: external staging path and bounded timeout required")
    lods = ["pc", "mobile"] if a.lod == "both" else [a.lod]
    try:
        commit = git(repo, "rev-parse", "HEAD")
        identity, sources = source_identity(repo, commit, a.site, a.lod, a.atlas, a.style)
        version = subprocess.check_output([a.godot, "--version"], text=True, timeout=15,
                                          stderr=subprocess.DEVNULL).strip()
        if not version.startswith("4."):
            raise ValueError("Godot 4.x executable required")
        identity["engine"] = version
        key_scope = {**identity, "source_hashes": {k: v for k, v in identity["source_hashes"].items()
                    if k != (GAME / "data/explore.json").as_posix()}}
        key = sha(canonical(key_scope))
        if out.exists():
            receipt = cache_read(out, key, lods, identity)
            print(json.dumps({"status": "DUPLICATE_VERIFIED_REVIEW_ONLY", "key": key,
                              "receipt": str(out / "receipt.json"), "outputs": [{k: o[k] for k in ("lod", "candidate", "sha256", "bytes")} for o in receipt["outputs"]]}, ensure_ascii=False))
            return 0
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as e:
        print(json.dumps({"status": "HOLD", "reason": str(e)[:500], "production_activation": False}))
        return 1
    out.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": SCHEMA, "key": key, "source_commit": commit, "identity": identity,
               "status": "HOLD", "production_activation": False, "visual_approval": False,
               "native_render_verified": False, "outputs": []}
    deadline = time.monotonic() + a.timeout
    try:
        with tempfile.TemporaryDirectory(prefix="fixture_", dir=out) as temp:
            fixture = Path(temp)
            for name in FIXTURE:
                (fixture / name).write_bytes(sources[(TOOL / name).as_posix()])
            staged = []
            for lod in lods:
                remaining = deadline - time.monotonic()
                if remaining < 1:
                    raise ValueError("shared native job time exhausted")
                name = lod + "_HOLD.scn"
                target = fixture / name
                args = [a.godot, "--headless", "--path", str(fixture), "--script", "stage_native.gd",
                        "--", a.site, identity["port"], lod, str(target)]
                if a.atlas:
                    args += [str(repo / GAME / name) for name in ATLAS]
                if a.style == "cartoon": args.append("--cartoon")
                result = checked_result(run_child(args, out / (lod + ".log"), remaining), identity, lod)
                if not target.is_file() or not target.stat().st_size:
                    raise ValueError("native candidate missing")
                staged.append((target, {"lod": lod, "candidate": name, "sha256": sha(target.read_bytes()),
                                      "bytes": target.stat().st_size, "native": result}))
            # A changed current checkout/recipe cannot produce a reusable success receipt.
            if git(repo, "rev-parse", "HEAD") != commit or source_identity(repo, commit, a.site, a.lod, a.atlas, a.style)[0] != {k: v for k, v in identity.items() if k != "engine"}:
                raise ValueError("source checkout changed during production")
            for target, row in staged:
                os.replace(target, out / row["candidate"])
                receipt["outputs"].append(row)
            receipt.update(status="REVIEW_HOLD", reason="isolated native geometry/collision scene; no gameplay or visual approval",
                           target_godot_43_fixture=version.startswith("4.3"))
    except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as e:
        receipt.update(reason=str(e)[:500])
    (out / "receipt.json").write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": receipt["status"], "key": key, "reason": receipt["reason"],
                      "lods": [o["lod"] for o in receipt["outputs"]], "production_activation": False}, ensure_ascii=False))
    return 0 if receipt["status"] == "REVIEW_HOLD" else 1

if __name__ == "__main__":
    raise SystemExit(main())

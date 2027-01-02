#!/usr/bin/env python3
"""Common Vibe adapter for existing canonical interior profiles. No live activation."""
import hashlib
import json
import os
from pathlib import Path
import subprocess

import vibe_native_job as native
from interiors import vibe_interior_stage as stage

KIND = "interior_stage"
ALLOWED = {"schema", "platform", "kind", "site", "lod", "atlas", "style"}

def _engine():
    # Trusted runner configuration only, not a path/command supplied by job JSON.
    executable = os.environ.get("SEA_LEDGER_GODOT", "godot")
    try:
        version = subprocess.check_output([executable, "--version"], text=True,
                                          stderr=subprocess.DEVNULL, timeout=15).strip()
    except (OSError, subprocess.SubprocessError):
        version = "UNAVAILABLE"
    return executable, version

def identity(job, jobpath, source_commit):
    """Exact canonical slot, installed recipe and runtime version, not unrelated catalog bytes."""
    if (job.get("schema") != native.SCHEMA or job.get("platform") != "godot"
        or job.get("kind") != KIND or set(job) - ALLOWED):
        raise ValueError("invalid Godot interior job fields")
    site = job.get("site")
    lod = job.get("lod", "both")
    atlas = job.get("atlas", False)
    style = job.get("style", "realistic")
    if site not in stage.PROFILES or lod not in ("both", "pc", "mobile") or type(atlas) is not bool or style not in ("realistic", "cartoon"):
        raise ValueError("existing canonical interior site, LOD and boolean atlas required")
    facts, _ = stage.source_identity(native.ROOT.resolve(), source_commit, site, lod, atlas, style)
    _, adapter_sha = stage.committed(native.ROOT.resolve(), source_commit, stage.TOOL / "vibe_interior_adapter.py")
    _, version = _engine()
    facts["source_hashes"] = {name: digest for name, digest in facts["source_hashes"].items()
                              if name != (stage.GAME / "data/explore.json").as_posix()}
    facts.update(adapter_sha256=adapter_sha, engine=version, target_43=version.startswith("4.3."))
    return facts

def run(job, jobpath, out, report, key, timeout):
    """Stage via the existing bounded native entrypoint; return common candidate records."""
    commit = report["source_commit"]
    current = identity(job, jobpath, commit)
    # Accept the exact category identity, or the same fields in the shared batch key.
    if any(key.get(k) != v for k, v in current.items()):
        raise ValueError("interior recipe or canonical slot identity changed")
    report.update(recipe_family=KIND, site=current["site"], port=current["port"],
                  lod=current["lod"], art_style=current["art_style"], material_mode=current["materials"], source_engine=current["engine"])
    if not current["target_43"]:
        report.update(status="HOLD", reason="target Godot 4.3 runner unavailable; no stage or activation")
        return
    if timeout < 10:
        report.update(status="HOLD", reason="insufficient shared job timeout for native interior")
        return
    executable, version = _engine()
    if version != current["engine"] or not version.startswith("4.3."):
        raise ValueError("native engine changed before staging")
    output = out / "interior_stage"
    args = ["--repo", native.ROOT, "--site", current["site"], "--lod", current["lod"], "--out", output,
            "--godot", executable, "--timeout", min(timeout - 5, stage.MAX_TIMEOUT)]
    if current["art_style"] == "cartoon":
        args += ["--style", "cartoon"]
    if current["materials"] == "exact_existing_atlas":
        args.append("--atlas")
    script = native.GAME / "tools/interiors/vibe_interior_stage.py"
    code = native.call(script, args, out, timeout, report)
    manifest = native.within(output, "receipt.json")
    receipt = native.read_json(manifest)
    report.update(stage_manifest=manifest.relative_to(out).as_posix(),
                  stage_manifest_sha256=native.digest(manifest))
    if code != 0 or receipt.get("status") != "REVIEW_HOLD":
        report.update(status="HOLD", reason="existing canonical interior producer held; see local receipt")
        return
    if (receipt.get("schema") != stage.SCHEMA or receipt.get("source_commit") != commit
        or receipt.get("production_activation") is not False or receipt.get("visual_approval") is not False
        or receipt.get("native_render_verified") is not False or receipt.get("target_godot_43_fixture") is not True):
        raise ValueError("interior stage receipt is not target-4.3 review-only evidence")
    facts = receipt["identity"]
    scoped = {**facts, "source_hashes": {k: v for k, v in facts["source_hashes"].items()
              if k != (stage.GAME / "data/explore.json").as_posix()}}
    if any(current.get(k) != v for k, v in scoped.items()) or receipt["key"] != stage.sha(stage.canonical(scoped)):
        raise ValueError("interior stage identity differs from scheduled recipe")
    lods = ["pc", "mobile"] if current["lod"] == "both" else [current["lod"]]
    rows = receipt.get("outputs", [])
    if sorted(r.get("lod") for r in rows) != sorted(lods):
        raise ValueError("missing expected interior LOD candidates")
    records = []
    for row in rows:
        lod = row["lod"]
        if row["candidate"] != lod + "_HOLD.scn":
            raise ValueError("unexpected interior candidate name")
        p = native.within(output, row["candidate"])
        if native.digest(p) != row["sha256"] or p.stat().st_size != row["bytes"]:
            raise ValueError("retained candidate SHA/size mismatch")
        measured = stage.checked_result(row["native"], facts, lod)
        # Engine.get_version_info().string formats the same pinned 4.3 binary as 4.3-stable (official); CLI --version uses dots.
        if measured["engine"] != "4.3-stable (official)" or current["engine"] != "4.3.stable.official.77dcf97d8":
            raise ValueError("native result not from target engine")
        records.append({"candidate": p.relative_to(out).as_posix(), "sha256": row["sha256"], "bytes": row["bytes"],
                        "lod": lod, "triangles": measured["before"]["triangles"], "boxes": measured["before"]["boxes"],
                        "texture_slots": measured["before"]["readable_texture_slots"]})
    if identity(job, jobpath, commit) != current:
        raise ValueError("interior source changed during staging")
    report.update(status="REVIEW_HOLD", outputs=records,
                  reason="target-engine isolated packed scene; not actual gameplay/visual approval")

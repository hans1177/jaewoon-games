#!/usr/bin/env python3
"""Existing Godot trade-good specialist: exact original provenance, measured material profile, no adoption."""
import copy
import hashlib
import json
from pathlib import Path, PurePosixPath
import struct

import vibe_native_job as native
import vibe_active_stage as active

KIND = "goods_profile"
GOODS = frozenset(("apple", "potato", "milk", "gum_arabic"))
GUM_SHA = "fe3fad97557ed2948b232cc8b85454ffa2d265487f9b19a9edf9e6e6eb715d0b"
PROFILE = "gum_arabic_original_v2"
PROFILE_PATH = "tools/goods3d/cargo_material_profile.py"
ALLOWED = {"schema", "platform", "kind", "good"}

def encode(data):
    return json.dumps(data, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def tracked_file(commit, rel):
    p = native.GAME / rel
    if not p.is_file() or p.is_symlink() or not p.resolve().is_relative_to(native.GAME.resolve()):
        raise ValueError("missing or outside Godot source: " + rel)
    raw = p.read_bytes()
    if not active.tracked(commit, "godot-games/sea-ledger/" + rel, raw):
        raise ValueError("source differs from committed bytes: " + rel)
    return raw

def identity(job, jobpath, source_commit):
    """The direct existing GoodIcon model path is proven from committed source; not an observed gameplay receipt."""
    if (job.get("schema") != native.SCHEMA or job.get("platform") != "godot"
        or job.get("kind") != KIND or set(job) - ALLOWED or job.get("good") not in GOODS):
        raise ValueError("only exact original Godot trade goods with approved per-item provenance")
    good = job["good"]
    rel = "assets/goods3d_glb/" + good + ".glb"
    raw = tracked_file(source_commit, rel)
    provenance, reason = active.committed_provenance(source_commit, PurePosixPath(rel), raw)
    if provenance is None:
        raise ValueError(reason)
    catalog = json.loads(tracked_file(source_commit, "data/ports.json"))
    record = catalog["Goods"].get(good)
    if not isinstance(record, dict) or record.get("id") != good:
        raise ValueError("direct good missing from exact committed catalog")
    mapping = json.loads(tracked_file(source_commit, "data/goods3d.json"))
    if mapping.get(good) != good:
        raise ValueError("canonical direct route changed")
    icon = tracked_file(source_commit, "scripts/good_icon.gd").decode("utf-8")
    # This is deliberately fail-closed if direct routing semantics change.
    route_lines = [
        'return str(KIN.get(gid, gid)) if not ResourceLoader.exists("res://assets/goods3d_glb/%s.glb" % gid) else gid',
        'var made := "res://assets/goods3d_glb/%s.glb" % _kin(gid)',
        'if ResourceLoader.exists(made):\n\t\treturn made',
    ]
    if any(icon.count(line) != 1 for line in route_lines):
        raise ValueError("direct GoodIcon path semantics changed")
    profile = PROFILE if good == "gum_arabic" and sha(raw) == GUM_SHA else None
    scope = {"good": good, "canonical_record": record, "runtime_path": "res://" + rel,
             "runtime_sha256": sha(raw), "source_git_blob": provenance["source_git_blob"],
             "proof_sha256": provenance["proof_sha256"],
             "asset_sources_sha256": provenance["asset_sources_sha256"],
             "direct_route_sha256": sha("\n".join(route_lines).encode()), "profile": profile,
             "adapter_sha256": sha(tracked_file(source_commit, "tools/vibe_goods_adapter.py")),
             "provenance_adapter_sha256": sha(tracked_file(source_commit, "tools/vibe_active_stage.py"))}
    if profile:
        scope["profile_source_sha256"] = sha(tracked_file(source_commit, PROFILE_PATH))
    scope["slot_scope_sha256"] = sha(encode(scope))
    return scope

def load_glb(raw):
    if len(raw) < 28 or struct.unpack_from("<4sII", raw) != (b"glTF", 2, len(raw)):
        raise ValueError("invalid GLB header")
    n, kind = struct.unpack_from("<I4s", raw, 12)
    if kind != b"JSON" or n % 4 or 20 + n + 8 > len(raw):
        raise ValueError("invalid GLB JSON chunk")
    size, kind = struct.unpack_from("<I4s", raw, 20 + n)
    if kind != b"BIN\0" or size % 4 or 28 + n + size != len(raw):
        raise ValueError("invalid GLB binary chunk")
    doc = json.loads(raw[20:20+n]); binary = raw[28+n:]
    if len(doc.get("buffers", [])) != 1 or doc["buffers"][0].get("uri") or doc["buffers"][0].get("byteLength") != len(binary):
        raise ValueError("unsupported external/ambiguous GLB buffer")
    return doc, binary

def image_bytes(doc, binary, index):
    im = doc["images"][index]
    view = doc["bufferViews"][im["bufferView"]]
    start = view.get("byteOffset", 0); size = view["byteLength"]
    if im.get("uri") or view.get("buffer", 0) != 0 or start < 0 or size <= 0 or start + size > len(binary):
        raise ValueError("invalid embedded image bytes")
    return binary[start:start+size]

def validate_profile(source, candidate, result):
    """Independent byte/structure audit of only the existing four resin-color texture variants."""
    before_raw = source.read_bytes(); after_raw = candidate.read_bytes()
    before, oldbin = load_glb(before_raw); after, newbin = load_glb(after_raw)
    if (result.get("profile") != PROFILE or result.get("status") != "REVIEW_ONLY_HOLD"
        or result.get("production_activation") is not False or result.get("visual_approval") is not False
        or result.get("source_sha256") != sha(before_raw) or result.get("output_sha256") != sha(after_raw)
        or result.get("source_bytes") != len(before_raw) or result.get("output_bytes") != len(after_raw)
        or result.get("original_geometry_uv_normals_all_binary_preserved") is not True):
        raise ValueError("profile receipt/source/output identity mismatch")
    for k in set(before) | set(after):
        if k not in ("materials", "images", "textures", "bufferViews", "buffers") and before.get(k) != after.get(k):
            raise ValueError("nonmaterial GLB metadata changed: " + k)
    if newbin[:len(oldbin)] != oldbin or len(newbin) <= len(oldbin):
        raise ValueError("original mesh/image binary changed or candidate absent")
    if len(after["materials"]) != len(before["materials"]):
        raise ValueError("material count changed")
    for k in ("images", "textures", "bufferViews"):
        if len(after[k]) != len(before[k]) + 4 or after[k][:len(before[k])] != before[k]:
            raise ValueError("original image/texture/view changed: " + k)
    oldbuf = copy.deepcopy(before["buffers"][0]); newbuf = copy.deepcopy(after["buffers"][0])
    oldbuf.pop("byteLength"); newbuf.pop("byteLength")
    if oldbuf != newbuf:
        raise ValueError("buffer metadata changed")
    changes = result.get("material_changes", [])
    if len(changes) != 4:
        raise ValueError("exact four material changes required")
    for i, orig in enumerate(before["materials"]):
        cand = copy.deepcopy(after["materials"][i])
        if i in (2,3,4,5):
            name = "Acacia dry tear shade " + str(i-2)
            if orig["name"] != name or changes[i-2].get("material") != name:
                raise ValueError("unexpected semantic material")
            texture_index = cand["pbrMetallicRoughness"]["baseColorTexture"]["index"]
            if texture_index != len(before["textures"]) + i-2:
                raise ValueError("unexpected changed texture reference")
            image_idx = after["textures"][texture_index]["source"]
            if image_idx != len(before["images"]) + i-2 or after["images"][image_idx].get("mimeType") != "image/png":
                raise ValueError("unexpected changed image reference")
            data = image_bytes(after, newbin, image_idx)
            if sha(data) != changes[i-2].get("new_image_sha256"):
                raise ValueError("changed image digest mismatch")
            prior_tex_idx = orig["pbrMetallicRoughness"]["baseColorTexture"]["index"]
            newtex = copy.deepcopy(after["textures"][texture_index]); oldtex = copy.deepcopy(before["textures"][prior_tex_idx])
            newtex.pop("source"); oldtex.pop("source")
            if newtex != oldtex:
                raise ValueError("sampler/texture properties changed")
            cand["pbrMetallicRoughness"]["baseColorTexture"]["index"] = prior_tex_idx
        if cand != orig:
            raise ValueError("non-approved material property changed")
    a = native.actual_glb(source); b = native.actual_glb(candidate)
    for key in ("triangles", "joints", "clips", "topology"):
        if a[key] != b[key]:
            raise ValueError("native geometry measurement changed: " + key)
    if not 0 < a["triangles"] <= 12000 or a["joints"] or a["clips"]:
        raise ValueError("existing item outside static trade-good budget")
    return a,b

def run(job, jobpath, out, report, key, timeout):
    commit = report["source_commit"]
    current = identity(job, jobpath, commit)
    if any(key.get(k) != v for k, v in current.items()):
        raise ValueError("scheduled trade-good source/profile changed")
    source = native.GAME / current["runtime_path"].removeprefix("res://")
    report.update(runtime_path=current["runtime_path"], runtime_sha256=current["runtime_sha256"],
                  slot_scope_sha256=current["slot_scope_sha256"], recipe_family=KIND,
                  canonical_good=current["good"], profile=current["profile"],
                  active_game_observed=False)
    if current["profile"] is None:
        # No unreviewed material inference/recolor. Existing shared receipt format
        # lets the batch deduplicate this terminal unchanged exact slot.
        row = {"runtime_path":current["runtime_path"], "runtime_sha256":current["runtime_sha256"],
               "slot_scope_sha256":current["slot_scope_sha256"], "status":"NO_CHANGE"}
        manifest = out / "goods_profile_manifest.json"
        manifest.write_text(json.dumps({"production_activation":False,"rows":[row]}, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
        report.update(status="NO_CHANGE_OR_HOLD", reason="no exact installed material repair recipe; existing original retained",
                      stage_manifest=manifest.name, stage_manifest_sha256=native.digest(manifest))
        return
    stage = out / "goods_profile"
    code = native.call(native.GAME / PROFILE_PATH, ["--profile", PROFILE, "--source", source, "--out", stage], out, min(timeout, 120), report)
    if code != 0:
        raise ValueError("existing exact cargo profile refused input; see local producer log")
    manifest = native.within(stage, "gum_material_receipt.json")
    candidate = native.within(stage, "gum_arabic_amber_REVIEW.glb")
    data = native.read_json(manifest)
    a,b = validate_profile(source, candidate, data)
    if identity(job, jobpath, commit) != current:
        raise ValueError("trade-good source changed during staging")
    report.update(status="REVIEW_HOLD", outputs=[{**b,"candidate":candidate.relative_to(out).as_posix(),
                    "source_sha256":a["sha256"],"source_bytes":a["bytes"],"geometry_unchanged":True,
                    "material_changes":len(data["material_changes"])}],
                  stage_manifest=manifest.relative_to(out).as_posix(), stage_manifest_sha256=native.digest(manifest),
                  reason="exact existing cargo color-profile candidate, no visual/game approval")

#!/usr/bin/env python3
"""Godot active-use Vibe staging. Never writes game assets, Roblox assets, or registrations."""
import argparse
import copy
import hashlib
import io
import json
import re
import subprocess
import struct
import sys
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "godot-games/sea-ledger"
sys.path.insert(0, str(ROOT / "tools"))
# Only reuse platform-neutral GLB image helpers. Never call Roblox registry/refine/main.
import vibe_refine as vibe
from PIL import Image

SCHEMA = "sea-ledger-godot-active-use-v1"
ALLOWED = {"goods3d_glb", "people", "ships", "animals", "beasts", "ogres", "shared"}
# Explicit current project-original approved items in ASSET_SOURCES.md, exact per-item metadata required.
ORIGINAL_GOODS = {"apple", "potato", "milk", "gum_arabic"}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def blob(raw):
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()


def git_bytes(commit, path):
    p = subprocess.run(["git", "-C", str(ROOT), "show", f"{commit}:{path}"], capture_output=True)
    return p.stdout if p.returncode == 0 else None


def tracked(commit, path, raw):
    p = subprocess.run(["git", "-C", str(ROOT), "rev-parse", f"{commit}:{path}"], capture_output=True, text=True)
    return p.returncode == 0 and p.stdout.strip() == blob(raw)


def runtime_file(row):
    path = row.get("runtime_path")
    if not isinstance(path, str) or not path.startswith("res://assets/"): raise ValueError("not Godot runtime asset")
    rel = PurePosixPath(path.removeprefix("res://"))
    if rel.is_absolute() or ".." in rel.parts or len(rel.parts) < 3 or rel.parts[1] not in ALLOWED or rel.suffix != ".glb":
        raise ValueError("outside permitted active GLB scope")
    # Visual pilot excludes weapons and attachments/tools; the user requested character/clothing/ships/cargo/animals.
    if rel.parts[1] == "people" and rel.stem not in ("human_m", "human_f"):
        raise ValueError("attachment outside current pilot scope")
    path = GAME / rel
    if not path.resolve().is_relative_to(GAME.resolve()) or path.is_symlink(): raise ValueError("path escapes Godot game")
    return rel, path


def shared_review_status(commit, rel, raw):
    path = "godot-games/sea-ledger/data/native_vibe_receipts.json"
    b = git_bytes(commit, path)
    if not b: return {"reason": "shared_generated_requires_exact_native_approved_provenance"}
    try: receipt = json.loads(b)
    except (ValueError, TypeError): return {"reason": "malformed_native_shared_receipt"}
    if receipt.get("schema") != 1 or receipt.get("scope") != "sea-ledger-godot-native" or len(rel.parts) != 4:
        return {"reason": "native_shared_receipt_scope"}
    key = f"{rel.parts[2]}/{rel.stem}"
    entry = receipt.get("entries", {}).get(key, {})
    if not isinstance(entry, dict): return {"reason": "native_shared_receipt_scope"}
    qa = entry.get("nativeQa", {})
    status = str(entry.get("status", "MISSING"))
    return {"reason": "shared_native_approved_managed_by_sync" if status == "APPROVED"
            and entry.get("productionAllowed", True) is True and qa.get("preparedSha256") == sha(raw)
            and qa.get("stablePath") == "res://" + rel.as_posix() else "shared_native_hold_or_unverified",
            "native_receipt_path": path, "native_receipt_sha256": sha(b), "native_receipt_key": key,
            "native_receipt_status": status, "production_allowed": entry.get("productionAllowed", False)}


def committed_provenance(commit, rel, raw):
    """Return original evidence, never infer new permission from a staged filename."""
    rel_repo = f"godot-games/sea-ledger/{rel}"
    doc_path = "godot-games/sea-ledger/ASSET_SOURCES.md"
    doc = git_bytes(commit, doc_path)
    if not doc: return None, "missing_committed_asset_sources"
    text = doc.decode("utf-8")
    if rel.parts[1] == "shared":
        # Shared generated GLBs intentionally fail closed. Native sync team owns its exact APPROVED receipt schema;
        # do not use Roblox registration/marker as approval for Godot candidate creation.
        return None, "shared_generated_requires_exact_native_approved_provenance"
    if not tracked(commit, rel_repo, raw): return None, "untracked_or_changed_godot_runtime_blob"
    source = {"godot_source": rel_repo, "source_git_blob": blob(raw), "source_sha256": sha(raw),
              "source_commit": commit, "asset_sources_doc": doc_path, "asset_sources_sha256": sha(doc)}
    group = rel.parts[1]
    if group == "goods3d_glb" and rel.stem in ORIGINAL_GOODS:
        proof_path = rel_repo.removesuffix(".glb") + ".json"
        p = git_bytes(commit, proof_path)
        if not p: return None, "missing_exact_goods_proof"
        try: proof = json.loads(p)
        except (ValueError, TypeError): return None, "malformed_goods_proof"
        if proof.get("sha256") != sha(raw) or proof.get("good") != rel.stem or "채택" not in str(proof.get("verdict", "")):
            return None, "goods_proof_not_exactly_adopted"
        if "제3자 자료 없음" not in str(proof.get("model", "")): return None, "goods_rights_unclear"
        if "사과·감자·아라비아 고무·우유" not in text: return None, "missing_project_original_documentation"
        return {**source, "license_evidence": "project-original; exact adopted model and project source document",
                "proof_path": proof_path, "proof_sha256": sha(p), "original_proof": proof}, None
    # Exact direct source docs are retained; do not assign a license to ambiguous or rejected source families.
    patterns = {"people": ("assets/people/*", "MakeHuman/MPFB2 CC0"),
                "ships": ("assets/ships/*.glb", "프로젝트 원본 배"),
                "beasts": ("assets/beasts/*.glb", "자체 모양·뼈대·동작")}
    if group in patterns:
        first, second = patterns[group]
        evidence = next((line for line in text.splitlines() if first in line and second in line), "")
        if not evidence or "ship-pirate-small" == rel.stem: return None, "missing_exact_source_rights"
        return {**source, "license_evidence": evidence, "proof_path": doc_path}, None
    # No per-file explicit origin for remaining goods/animals/ogres in this pilot.
    return None, "per_file_source_license_or_review_missing"


def observed_materials(doc, row):
    """Only source material surfaces actually observed and unambiguously mapped by node name."""
    nodes = doc.get("nodes", [])
    meshes = doc.get("meshes", [])
    matches = {}
    for n in nodes:
        if isinstance(n.get("mesh"), int) and n.get("name"):
            matches.setdefault(n["name"], []).append(n)
    selected, used_nodes = set(), set()
    for rec in row.get("meshes", {}).values():
        candidates = matches.get(rec.get("node_name"), [])
        if len(candidates) != 1: continue
        node = candidates[0]
        mi = node["mesh"]
        if not 0 <= mi < len(meshes): continue
        primitives = meshes[mi].get("primitives", [])
        for surf in rec.get("source_surfaces", []):
            index = surf.get("surface")
            if type(index) is not int or not 0 <= index < len(primitives): continue
            mat = primitives[index].get("material")
            if type(mat) is not int or not 0 <= mat < len(doc.get("materials", [])): continue
            original_name = doc["materials"][mat].get("name", "")
            if not original_name or surf.get("material_name") != original_name: continue
            selected.add(mat)
            used_nodes.add((node.get("name"), index, mat))
    # A shared material still assigned to unobserved/hidden wardrobe pieces is left untouched.
    hidden = set()
    for n in nodes:
        mi = n.get("mesh")
        if type(mi) is not int or not 0 <= mi < len(meshes): continue
        for si, p in enumerate(meshes[mi].get("primitives", [])):
            mat = p.get("material")
            if (n.get("name"), si, mat) not in used_nodes: hidden.add(mat)
    return selected - hidden


def polish(raw, row, normal=False):
    doc, binary = vibe.mat.parse_glb(raw)
    original_doc, original_binary = copy.deepcopy(doc), bytes(binary)
    selected = observed_materials(doc, row)
    ops = []
    # Preserve Godot's native glTF factors; Roblox-specific color baking is intentionally never called.
    for i in sorted(selected):
        m = doc["materials"][i]
        pbr = m.get("pbrMetallicRoughness", {})
        base = pbr.get("baseColorTexture")
        if not isinstance(base, dict): continue
        img, data = vibe.tex_bytes(doc, binary, base["index"])
        if not data: continue
        try:
            im = Image.open(io.BytesIO(data)); im.load()
        except (ValueError, OSError): continue
        if max(im.size) > 2048:
            k = 2048 / max(im.size)
            converted = im.convert("RGBA" if im.mode in ("RGBA", "LA", "P") else "RGB")
            small = converted.resize(tuple(max(1, int(x*k)) for x in im.size), Image.Resampling.LANCZOS)
            tex = vibe.add_image(doc, binary, small, f"godot_active_base_{i}", "PNG" if small.mode == "RGBA" else "JPEG", base["index"])
            pbr["baseColorTexture"] = {**base, "index": tex}
            im = small
            ops.append({"material": i, "op": "base_texture_2048"})
        if normal and "normalTexture" not in m and min(im.size) >= 64:
            k = min(1.0, 1024/max(im.size))
            small = im.convert("RGB").resize(tuple(max(1, int(x*k)) for x in im.size), Image.Resampling.LANCZOS)
            image = vibe.derive_normal(small, strength=1.0)
            tx = vibe.add_image(doc, binary, image, f"godot_active_normal_{i}", source_texture=base["index"])
            m["normalTexture"] = {"index": tx, "scale": 0.3}
            for key in ("texCoord", "extensions"):
                if key in base: m["normalTexture"][key] = copy.deepcopy(base[key])
            ops.append({"material": i, "op": "review_soft_normal"})
    if not ops: return None, [], sorted(selected)
    output = vibe.mat.encode_glb(doc, binary)
    after, out_binary = vibe.mat.parse_glb(output)
    for key in ("nodes", "meshes", "accessors", "skins", "animations", "scenes", "scene"):
        if after.get(key) != original_doc.get(key): raise ValueError(f"geometry or scene changed: {key}")
    for key in ("bufferViews", "textures", "images", "samplers"):
        old = original_doc.get(key, [])
        if after.get(key, [])[:len(old)] != old: raise ValueError(f"original {key} changed")
    if bytes(out_binary)[:len(original_binary)] != original_binary: raise ValueError("original binary changed")
    for i, old in enumerate(original_doc.get("materials", [])):
        new = after["materials"][i]
        if i not in selected:
            if new != old: raise ValueError("unobserved material changed")
        else:
            check_old, check_new = copy.deepcopy(old), copy.deepcopy(new)
            if "normalTexture" not in check_old: check_new.pop("normalTexture", None)
            if "pbrMetallicRoughness" in old:
                if "baseColorTexture" in old["pbrMetallicRoughness"]:
                    check_new["pbrMetallicRoughness"]["baseColorTexture"] = old["pbrMetallicRoughness"]["baseColorTexture"]
            if check_old != check_new: raise ValueError("unapproved material property changed")
    return output, ops, sorted(selected)


def validate_capture(receipt, commit):
    """Same production capture requirements as the original stage, no fixture promotion."""
    if receipt.get("schema") != SCHEMA or receipt.get("capture_mode") != "native_main_play" or receipt.get("main_scene") != "res://scenes/main.tscn" or not str(receipt.get("engine", "")).startswith("4.3"):
        raise ValueError("actual main-game native observation receipt required; test or synthetic receipt not eligible")
    if not re.fullmatch("[0-9a-f]{40}", str(commit)) or receipt.get("source_commit") != commit:
        raise ValueError("receipt checkout mismatch; re-capture current game")
    if not isinstance(receipt.get("assets"), list) or not 0 < int(receipt.get("samples", 0)):
        raise ValueError("no actual runtime observation")
    if len(receipt["assets"]) > 4096: raise ValueError("bounded active inventory exceeded")


def slot_scope(row):
    """Content identity of exact observed surfaces; repeated samples do not affect recipe identity."""
    rel,path=runtime_file(row)
    if int(row.get("sample_count",0))<1 or not isinstance(row.get("meshes"),dict) or not row["meshes"]:
        raise ValueError("no observed mesh")
    raw=path.read_bytes()
    if sha(raw)!=row.get("runtime_sha256") or len(raw)!=row.get("bytes"):
        raise ValueError("runtime bytes changed")
    meshes=[]
    for path_key,m in sorted(row["meshes"].items()):
        if not isinstance(path_key,str) or not isinstance(m,dict) or int(m.get("observations",0))<1:
            raise ValueError("invalid observed mesh evidence")
        name=m.get("node_name")
        if not isinstance(name,str) or not isinstance(m.get("source_surfaces"),list):raise ValueError("invalid observed material evidence")
        surfaces=set()
        for v in m["source_surfaces"]:
            if not isinstance(v,dict) or type(v.get("surface")) is not int or not isinstance(v.get("material_name"),str):
                raise ValueError("invalid source surface evidence")
            surfaces.add((v["surface"],v["material_name"]))
        meshes.append({"path":path_key,"node_name":name,"surfaces":sorted(surfaces)})
    scope={"runtime_path":row["runtime_path"],"runtime_sha256":sha(raw),"bytes":len(raw),"meshes":meshes}
    return rel,path,raw,scope


def active_slot(receipt,commit,runtime_path):
    """Require original full native capture and committed provenance; never synthesize subreceipts."""
    validate_capture(receipt,commit)
    matches=[r for r in receipt["assets"] if isinstance(r,dict) and r.get("runtime_path")==runtime_path]
    if len(matches)!=1:raise ValueError("runtime slot absent or duplicated in capture")
    row=matches[0];rel,path,raw,scope=slot_scope(row)
    if rel.parts[1]=="shared":raise ValueError("shared runtime asset is managed only by existing native shared sync")
    provenance,reason=committed_provenance(commit,rel,raw)
    if provenance is None:raise ValueError(reason)
    scope.update(source_git_blob=provenance["source_git_blob"],asset_sources_sha256=provenance["asset_sources_sha256"],
                 proof_path=provenance["proof_path"],proof_sha256=provenance.get("proof_sha256",provenance["asset_sources_sha256"]))
    scope_sha=sha(json.dumps(scope,ensure_ascii=False,sort_keys=True,separators=(",",":")).encode())
    return row,rel,path,raw,provenance,scope_sha


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--receipt", type=Path, required=True)
    ap.add_argument("--out", type=Path, required=True, help="new external staging directory")
    ap.add_argument("--dry", action="store_true", help="report observed identity and candidate operations only")
    ap.add_argument("--runtime-path", help="process one exact visible slot from the original full capture")
    ap.add_argument("--soft-normal-review", action="store_true", help="optional review-only derived normal; never activates")
    args = ap.parse_args()
    receipt = json.loads(args.receipt.read_text(encoding="utf-8"))
    commit = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    try:
        validate_capture(receipt,commit)
        if args.runtime_path:
            active_slot(receipt,commit,args.runtime_path)
    except (ValueError,KeyError,TypeError,OSError) as e:
        raise SystemExit("HOLD: "+str(e))
    out = args.out.resolve()
    if out.is_relative_to(ROOT.resolve()) or out.exists(): raise SystemExit("HOLD: new external staging directory required")
    rows = []
    seen = set()
    for row in receipt["assets"]:
        if args.runtime_path and (not isinstance(row,dict) or row.get("runtime_path")!=args.runtime_path):continue
        if not isinstance(row, dict):
            rows.append({"status": "HOLD", "reason": "malformed_observation_row"})
            continue
        rec = {"runtime_path": row.get("runtime_path"), "status": "HOLD"}
        try:
            rel, path = runtime_file(row)
            if rel in seen: raise ValueError("duplicate active path")
            seen.add(rel)
            if int(row.get("sample_count", 0)) < 1 or not row.get("meshes"): raise ValueError("no observed mesh")
            raw = path.read_bytes()
            if sha(raw) != row.get("runtime_sha256") or len(raw) != row.get("bytes"): raise ValueError("runtime bytes changed")
            if rel.parts[1] == "shared":
                rec.update(shared_review_status(commit, rel, raw))
                rows.append(rec)
                continue
            provenance, reason = committed_provenance(commit, rel, raw)
            if provenance is None: raise ValueError(reason)
            data, ops, selected = polish(raw, row, args.soft_normal_review and rel.parts[1] in ("goods3d_glb", "ships"))
            rec.update(provenance=provenance, observed_source_materials=selected, operations=ops,
                       runtime_sha256=sha(raw), geometry_rig_animation_unchanged=True)
            if args.runtime_path:
                rec["slot_scope_sha256"]=active_slot(receipt,commit,args.runtime_path)[-1]
            if not data:
                rec.update(status="NO_CHANGE" if selected else "HOLD", reason="no_eligible_operations" if selected else "no_exact_unambiguous_visible_source_material")
            else:
                rec.update(status="REVIEW_ONLY", output_sha256=sha(data), output_git_blob=blob(data), bytes=len(data))
                if not args.dry:
                    dest = out / "candidates" / rel
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(data)
                    original = out / "originals" / rel
                    original.parent.mkdir(parents=True,exist_ok=True)
                    original.write_bytes(raw)
                    if sha(original.read_bytes())!=sha(raw):raise ValueError("retained original mismatch")
                    rec["original_copy"]=original.relative_to(out).as_posix()
                    rec["candidate"] = dest.relative_to(out).as_posix()
        except (ValueError, KeyError, TypeError, OSError, IndexError, AssertionError, struct.error) as e:
            rec["reason"] = str(e)[:240]
        rows.append(rec)
    result = {"schema": "sea-ledger-godot-active-vibe-stage-v1", "source_commit": commit,
              "receipt_sha256": sha(args.receipt.read_bytes()), "status": "REVIEW_ONLY", "dry": args.dry,
              "production_activation": False, "runtime_path": args.runtime_path, "rows": rows}
    if not args.dry:
        out.mkdir(parents=True, exist_ok=True)
        (out / "manifest.json").write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()

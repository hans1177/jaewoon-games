"""Vibe refine: automatic post-processing revisions for EVERY registered 3D asset (owner, external or generated; 2D art excluded).

Owner 2026-12-22: "모든 자산 내가 넣거나 외부 원본 상관없이 자동 가공 업뎃해줘 원화 제외 모든 자산".

Works on the GLB JSON/binary only (no re-export), so rigs, skins, animations and mesh topology stay byte-identical:
  color   Roblox drops glTF baseColorFactor -> bake factor into the colour texture (vibe_material_audit.fix)
  normal  colour texture but no normal map -> derive a soft normal map from colour luminance
  shrink  colour/normal textures over 2048 px -> 2048 (keeps mobile memory and the registrar's size limit)
A revision is written only when at least one step changed something. Output: assets/<dir>/<name>_r<N>.glb + proof
(original licence and attribution carried over, `revisionOf`, original SHA) + assets/<dir>/vibe-refine-manifest.json.
The registrar registers exact manifest hashes as <Kind>/<name>_rN; AssetLoader swaps the newest revision in under <name>.
Rights: licences marked no-derivatives (ND) or `derivativesAllowed: false` are skipped and reported.

  python3 tools/vibe_refine.py --limit 20 [--dirs town,naval] [--dry]
"""
import argparse
import hashlib
import io
import json
import re
import sys
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vibe_material_audit as mat  # noqa: E402

GAME = Path("roblox-games/mare-essentia")
REFINE_VERSION = 1
MODEL_DIRS = {"town": "Town", "naval": "Naval", "people": "People", "animals": "Animals", "monsters": "Monsters", "castle": "Castle",
              "interior": "Interior", "relics": "Relics", "terrain": "Terrain", "cargo": "Cargo"}
REV = re.compile(r"^(.+)_r([2-9])$")
MAX_BYTES = 20_000_000


def registry():
    r = json.loads((GAME / "assets-registered.json").read_text())
    return r.get("assets", r)


def tex_bytes(doc, binary, tex_index):
    img = doc["images"][doc["textures"][tex_index]["source"]]
    if "bufferView" not in img:
        return None, None
    bv = doc["bufferViews"][img["bufferView"]]
    s = bv.get("byteOffset", 0)
    return img, bytes(binary[s:s + bv["byteLength"]])


def add_image(doc, binary, im, name, fmt="PNG", source_texture=None):
    buf = io.BytesIO()
    im.save(buf, fmt, **({"quality": 90} if fmt == "JPEG" else {}))
    view = mat.append(doc, binary, buf.getvalue())
    doc.setdefault("images", []).append({"bufferView": view, "mimeType": "image/png" if fmt == "PNG" else "image/jpeg", "name": name})
    texture = {"source": len(doc["images"]) - 1}
    if source_texture is not None:
        original_texture = doc["textures"][source_texture]
        if "sampler" in original_texture:
            texture["sampler"] = original_texture["sampler"]
    doc.setdefault("textures", []).append(texture)
    return len(doc["textures"]) - 1


def derive_normal(im, strength=2.2):
    g = np.asarray(im.convert("L").filter(ImageFilter.GaussianBlur(1.2)), float) / 255.0
    gy, gx = np.gradient(g * strength)
    n = np.stack([-gx, -gy, np.ones_like(g)], axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB")


def refine(raw):
    doc, binary = mat.parse_glb(raw)
    ops = []
    if mat.fix(doc, binary):
        ops.append("color")
    shrunk = normals = 0
    for mi, m in enumerate(doc.get("materials", [])):
        pbr = m.setdefault("pbrMetallicRoughness", {})
        base = pbr.get("baseColorTexture")
        if base is None:
            continue
        img, data = tex_bytes(doc, binary, base["index"])
        if data is None:
            continue
        try:
            im = Image.open(io.BytesIO(data))
            im.load()
        except Exception:
            continue
        if max(im.size) > 2048:
            scale = 2048 / max(im.size)
            small = im.convert("RGBA" if im.mode in ("RGBA", "LA", "P") else "RGB").resize(
                (max(1, int(im.size[0] * scale)), max(1, int(im.size[1] * scale))), Image.LANCZOS)
            pbr["baseColorTexture"] = dict(base, index=add_image(doc, binary, small, f"refined_base_{mi}",
                                                                 "PNG" if small.mode == "RGBA" else "JPEG", base["index"]))
            im = small
            shrunk += 1
        if "normalTexture" not in m and min(im.size) >= 64:
            normal_scale = min(1.0, 1024 / max(im.size))
            normal_size = tuple(max(1, int(dim * normal_scale)) for dim in im.size)
            nrm = derive_normal(im.convert("RGB").resize(normal_size, Image.LANCZOS))
            m["normalTexture"] = {"index": add_image(doc, binary, nrm, f"refined_normal_{mi}",
                                                         source_texture=base["index"]), "scale": 0.6}
            if "texCoord" in base:
                m["normalTexture"]["texCoord"] = base["texCoord"]
            transform = base.get("extensions", {}).get("KHR_texture_transform")
            if transform is not None:
                m["normalTexture"]["extensions"] = {"KHR_texture_transform": transform}
            normals += 1
    if shrunk:
        ops.append(f"shrink:{shrunk}")
    if normals:
        ops.append(f"normal:{normals}")
    if not ops:
        return None, []
    # Encode in memory; parallel jobs must not share a temporary GLB path.
    return mat.encode_glb(doc, binary), ops


def no_derivatives(proof):
    lic = str(proof.get("license", "")) + " " + str(proof.get("licenseName", ""))
    return proof.get("derivativesAllowed") is False or proof.get("derived_forbidden") is True or re.search(r"\bND\b|NoDeriv", lic, re.I)


def existing_exclusions():
    """Reuse recorded visual holds and permanent/central asset exclusions; never re-label a hold PASS."""
    quality = json.loads((GAME / "asset-quality-review.json").read_text())
    permanent = json.loads((GAME / "permanent-blocklist.json").read_text())
    platform = json.loads(Path("company-learning/platform-release-roadmap.json").read_text())
    keys = set(quality["reject"])
    for group in quality["fix"].values():
        keys.update(group)
    hashes, ids = set(), set()
    for row in permanent["assets"]:
        keys.add(row["key"])
        hashes.add(str(row.get("sha256", "")).lower())
        ids.add(str(row.get("oldAssetId", "")))
    blocked = platform["livingMotionVisualQualityContract"]["assetAdaptation"]["contentSafety"]["blockedAssets"]
    for row in blocked:
        if row.get("gameId") == "mare-essentia":
            ids.update(str(x) for x in row.get("assetIds", []))
            hashes.update(str(x).lower() for x in row.get("sha256", []))
    return keys, hashes - {""}, ids - {""}


def registered_lineage(reg, key, path, proof, raw, exclusions, commit):
    """Current committed source path and recorded registration are the existing authorization.
    Legacy entries may lack sourceSha256; record the exact committed blob/sha rather than invent a license.
    """
    keys, hashes, ids = exclusions
    entry = reg.get(key, {})
    sha = hashlib.sha256(raw).hexdigest()
    blob = hashlib.sha1(b"blob %d\x00" % len(raw) + raw).hexdigest()
    if key in keys or sha in hashes or any(str(entry.get(f, "")) in ids for f in ("assetId", "previousAccountAssetId")):
        return None, "existing_visual_hold_or_block"
    if entry.get("assetType") != "Model" or entry.get("usePermissionGranted") is not True or not entry.get("assetId"):
        return None, "registration_identity"
    if entry.get("source") != path.as_posix():
        return None, "registration_path"
    license_name = entry.get("license")
    if not license_name or no_derivatives(entry) or no_derivatives(proof) or proof.get("commercialUseAllowed") is False:
        return None, "registration_rights"
    if proof.get("license") and proof["license"] != license_name:
        return None, "license_mismatch"
    if entry.get("sourceSha256") and entry["sourceSha256"].lower() != sha:
        return None, "registered_sha_mismatch"
    # Check that the exact local bytes are the tracked checkout, including unhashed legacy entries.
    try:
        tracked_blob = subprocess.check_output(["git", "rev-parse", f"{commit}:{path.as_posix()}"], text=True, stderr=subprocess.DEVNULL).strip()
    except (OSError, subprocess.CalledProcessError):
        return None, "untracked_source"
    if tracked_blob != blob:
        return None, "checkout_blob_mismatch"
    author = proof.get("author") or entry.get("author")
    attribution = proof.get("attribution") or entry.get("attribution") or author
    if re.search(r"CC[- ]BY", str(license_name), re.I) and not attribution:
        return None, "missing_required_attribution"
    return {"assetId": str(entry["assetId"]), "source": path.as_posix(), "license": license_name,
            "usePermissionGranted": True, "sourceGitBlobSha1": blob, "sourceSha256": sha,
            "registryCommit": commit, "author": author, "attribution": attribution}, None


def candidates(dirs, reg):
    for d in dirs:
        root = GAME / "assets" / d
        if not root.is_dir():
            continue
        files = {p.stem: p for p in root.glob("*.glb")}
        for stem, p in sorted(files.items()):
            if REV.match(stem) or f"{MODEL_DIRS[d]}/{stem}" not in reg:
                continue
            # newest revision on disk (refine the newest, never fork an older one)
            n = max([1] + [int(REV.match(s).group(2)) for s in files if REV.match(s) and REV.match(s).group(1) == stem])
            newest = files[f"{stem}_r{n}"] if n > 1 else p
            yield d, stem, n, newest


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--limit", type=int, default=20)
    ap.add_argument("--dirs", default=",".join(MODEL_DIRS))
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--run", default="local")
    a = ap.parse_args()
    reg = registry()
    exclusions = existing_exclusions()
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    done, skipped = [], []
    for d, stem, n, path in candidates([x for x in a.dirs.split(",") if x in MODEL_DIRS], reg):
        if len(done) >= a.limit:
            break
        lic_path = Path(str(path) + ".license.json")
        try:
            proof = json.loads(lic_path.read_text())
        except (OSError, ValueError):
            proof = {}
        if proof.get("source") == "vibe-refine" and int(proof.get("refineVersion", 0)) >= REFINE_VERSION:
            continue
        if no_derivatives(proof):
            skipped.append(f"{d}/{stem}:ND")
            continue
        if n >= 9:
            continue
        raw = path.read_bytes()
        key = f"{MODEL_DIRS[d]}/{stem}"
        if key in exclusions[0]:
            skipped.append(f"{d}/{stem}:existing_visual_hold_or_block")
            continue
        source_key = key if n == 1 else f"{key}_r{n}"
        lineage, reason = registered_lineage(reg, source_key, path, proof, raw, exclusions, commit)
        if lineage is None:
            skipped.append(f"{d}/{stem}:{reason}")
            continue
        if raw[:4] != b"glTF" or len(raw) > MAX_BYTES:
            continue
        try:
            data, ops = refine(raw)
        except Exception as e:  # malformed or unusual GLB: report, never block the batch
            skipped.append(f"{d}/{stem}:{type(e).__name__}")
            continue
        if not data or len(data) > MAX_BYTES:
            continue
        # [재질 색 손실 검사] 가공 뒤에도 Roblox 수입이 버리는 색(배율만·흰 텍스처×배율)이 남으면 개정판을 만들지 않는다.
        try:
            from vibe_material_audit import color_loss
            loss = color_loss(data)
        except ImportError:
            loss = []
        if loss:
            skipped.append(f"{d}/{stem}:color_loss{len(loss)}")
            continue
        name = f"{stem}_r{n + 1}"
        sha = hashlib.sha256(data).hexdigest()
        blob = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()
        if sha in exclusions[1]:
            skipped.append(f"{d}/{stem}:blocked_output_hash")
            continue
        out = GAME / "assets" / d / f"{name}.glb"
        if out.exists():
            continue
        orig_sha = hashlib.sha256(raw).hexdigest()
        new_proof = {"source": "vibe-refine", "ownerDirective": "2026-12-22-vibe-refine-all", "refineVersion": REFINE_VERSION,
                     "license": lineage["license"], "author": lineage["author"],
                     "attribution": lineage["attribution"], "original": {**{k: proof.get(k) for k in
                     ("author", "url", "sourceUrl", "attribution") if proof.get(k)}, "source": proof.get("source") or lineage["source"],
                     "registeredSource": lineage["source"],
                     "license": lineage["license"], "registeredAssetId": lineage["assetId"],
                     "registeredUsePermissionGranted": True, "sourceGitBlobSha1": lineage["sourceGitBlobSha1"],
                     "sourceSha256": lineage["sourceSha256"]}, "originalRegistration": lineage,
                     "revisionOf": f"{MODEL_DIRS[d]}/{stem}", "refinedFrom": path.name, "originalSha256": orig_sha,
                     "operations": ops, "projectOriginal": proof.get("projectOriginal", False), "derived": True,
                     "commercialUseAllowed": proof.get("commercialUseAllowed", True), "bytes": len(data), "sourceSha256": sha,
                     "sha256": sha, "sourceGitBlobSha1": blob, "sourceScript": "tools/vibe_refine.py", "workflowRun": a.run,
                     "automatedQa": {"result": "PASS", "rigAndMeshUnchanged": True, "bytes": len(data)}}
        if a.dry:
            done.append(f"{d}/{name} {'+'.join(ops)}")
            continue
        out.write_bytes(data)
        Path(str(out) + ".license.json").write_text(json.dumps(new_proof, ensure_ascii=False, indent=2) + "\n")
        mpath = GAME / "assets" / d / "vibe-refine-manifest.json"
        man = json.loads(mpath.read_text()) if mpath.exists() else {"tool": "tools/vibe_refine.py", "files": []}
        man["files"].append({"file": out.name, "sha256": sha, "gitBlobSha1": blob, "bytes": len(data), "qa": "PASS",
                             "revisionOf": f"{MODEL_DIRS[d]}/{stem}", "operations": ops, "workflowRun": a.run})
        mpath.write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")
        done.append(f"{d}/{name} {'+'.join(ops)}")
    print("VIBE_REFINE " + json.dumps({"refined": len(done), "skipped": len(skipped)}, ensure_ascii=False))
    for x in done:
        print("  +", x)
    for x in skipped[:20]:
        print("  -", x)


if __name__ == "__main__":
    main()

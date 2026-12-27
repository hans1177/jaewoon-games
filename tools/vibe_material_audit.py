"""Vibe material audit: find (and fix) glTF colours that Roblox's importer drops.

Studio findings 2026-12-21/22 (Mare Essentia): three asset families rendered white/grey in game although their
GLBs were coloured -
  * factor-only materials (baseColorFactor, no baseColorTexture): itembox captain outfits, v1 refit-kit barrels
  * near-white texture x coloured factor: acc_feather_hat (gold band, burgundy brim, cream plume)
Roblox keeps the texture but not the factor, so the colour lives only in the factor and is lost.

Audit (default) prints one line per risky primitive and exits 1 if any are found (use in generator QA).
--fix writes a copy where every risky material's factor is baked into a texture (multiplied into the existing
texture, or a small solid texture for factor-only materials; constant UVs are added when a primitive has none),
and the factor is reset to white - so the import keeps exactly the colour the GLB shows in Blender.

  python3 tools/vibe_material_audit.py assets/people/acc_feather_hat.glb [more.glb ...]
  python3 tools/vibe_material_audit.py --fix --out build/fixed assets/people/acc_feather_hat.glb
  python3 tools/vibe_material_audit.py --ship-finish-plan assets/ships/dhow.glb > finish_plan.json
  The optional ship plan reports role/UV/PBR source maps only; no output GLB, no added gate.
"""
import argparse
import hashlib
import math
import io
import json
import struct
import sys
from pathlib import Path

try:   # 스테이지 단계(시스템 파이썬, numpy·PIL 없음)에서도 색 배율 전용 검사는 돌아가게 지연 의존
    import numpy as np
    from PIL import Image
except ImportError:  # pragma: no cover - 러너 기본 파이썬
    np = None
    Image = None

WHITE = 0.98       # factor channels above this are "no tint"
PALE = 0.60        # texture mean above this (all channels) is a tint-me texture


def read_glb(path):
    return parse_glb(Path(path).read_bytes(), path)


def parse_glb(raw, label="glb"):
    assert raw[:4] == b"glTF", label
    off, doc, binary = 12, None, b""
    while off < len(raw):
        ln, kind = struct.unpack_from("<I4s", raw, off)
        chunk = raw[off + 8:off + 8 + ln]
        if kind == b"JSON":
            doc = json.loads(chunk)
        elif kind == b"BIN\x00":
            binary = chunk
        off += 8 + ln
    return doc, bytearray(binary)


def encode_glb(doc, binary):
    while len(binary) % 4:
        binary.append(0)
    doc.setdefault("buffers", [{}])[0]["byteLength"] = len(binary)
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    out = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(binary))
    out += struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(binary), b"BIN\x00") + bytes(binary)
    return out


def write_glb(path, doc, binary):
    Path(path).write_bytes(encode_glb(doc, binary))


def image_of(doc, binary, tex_index):
    img = doc["images"][doc["textures"][tex_index]["source"]]
    if "bufferView" not in img:
        return None
    bv = doc["bufferViews"][img["bufferView"]]
    start = bv.get("byteOffset", 0)
    return Image.open(io.BytesIO(bytes(binary[start:start + bv["byteLength"]]))).convert("RGBA")


def append(doc, binary, data, target=None):
    while len(binary) % 4:
        binary.append(0)
    view = {"buffer": 0, "byteOffset": len(binary), "byteLength": len(data)}
    if target:
        view["target"] = target
    binary.extend(data)
    doc.setdefault("bufferViews", []).append(view)
    return len(doc["bufferViews"]) - 1


def to_srgb(c):
    c = np.clip(np.asarray(c, float), 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def audit(doc, binary):
    """Yield (mesh, prim index, material index, kind, factor, texture mean)."""
    mats = doc.get("materials", [])
    for mi, mesh in enumerate(doc.get("meshes", [])):
        for pi, prim in enumerate(mesh["primitives"]):
            m = prim.get("material")
            if m is None:
                continue
            pbr = mats[m].get("pbrMetallicRoughness", {})
            factor = pbr.get("baseColorFactor", [1, 1, 1, 1])[:3]
            if min(factor) >= WHITE:
                continue
            tex = pbr.get("baseColorTexture")
            if tex is None:
                yield mesh.get("name", f"mesh{mi}"), pi, m, "FACTOR_ONLY", factor, None
                continue
            if Image is None:   # 텍스처 평균색 검사는 numpy·PIL 있을 때만(배율만 쓰는 손실은 위에서 이미 걸림)
                continue
            im = image_of(doc, binary, tex["index"])
            mean = None if im is None else (np.asarray(im)[..., :3].reshape(-1, 3).mean(0) / 255).round(3).tolist()
            if mean is not None and min(mean) >= PALE:
                yield mesh.get("name", f"mesh{mi}"), pi, m, "PALE_TEXTURE_X_FACTOR", factor, mean


def color_loss(data):
    """QA gate for generators: list of risky primitives in GLB bytes (empty = safe to register)."""
    return list(audit(*parse_glb(data)))


def fix(doc, binary):
    fixed = set()
    solid = set()
    for name, pi, m, kind, factor, _ in list(audit(doc, binary)):
        if m in fixed:
            continue
        pbr = doc["materials"][m]["pbrMetallicRoughness"]
        srgb = to_srgb(factor)
        old_info = pbr.get("baseColorTexture")
        if kind == "FACTOR_ONLY":
            solid.add(m)
            im = Image.new("RGBA", (8, 8), tuple(int(round(v * 255)) for v in srgb) + (255,))
        else:
            im = image_of(doc, binary, pbr["baseColorTexture"]["index"])
            arr = np.asarray(im).astype(float) / 255
            c = arr[..., :3]
            lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)   # glTF: factor x linear texel
            arr[..., :3] = to_srgb(lin * np.asarray(factor, float))
            im = Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8))
        buf = io.BytesIO()
        im.save(buf, "PNG")
        view = append(doc, binary, buf.getvalue())
        doc.setdefault("images", []).append({"bufferView": view, "mimeType": "image/png", "name": f"baked_{m}"})
        new_texture = {"source": len(doc["images"]) - 1}
        if old_info is not None:
            old_texture = doc["textures"][old_info["index"]]
            if "sampler" in old_texture:
                new_texture["sampler"] = old_texture["sampler"]
        doc.setdefault("textures", []).append(new_texture)
        # Preserve UV set and texture transform for a baked existing image.
        pbr["baseColorTexture"] = dict(old_info or {}, index=len(doc["textures"]) - 1)
        pbr["baseColorFactor"] = [1, 1, 1, pbr.get("baseColorFactor", [1, 1, 1, 1])[3]]
        fixed.add(m)
    # factor-only primitives may have no UVs: give them a constant UV so the solid texture samples
    for mesh in doc.get("meshes", []):
        for prim in mesh["primitives"]:
            m = prim.get("material")
            if m in solid and "TEXCOORD_0" not in prim["attributes"]:
                count = doc["accessors"][prim["attributes"]["POSITION"]]["count"]
                view = append(doc, binary, np.full((count, 2), 0.5, np.float32).tobytes(), 34962)
                doc["accessors"].append({"bufferView": view, "componentType": 5126, "count": count, "type": "VEC2"})
                prim["attributes"]["TEXCOORD_0"] = len(doc["accessors"]) - 1
    return len(fixed)


# Opt-in source inventory for ship visual finish work. Never writes to a GLB,
# never changes the existing material audit/fix path, and is not a CI gate.
# Source naming follows the existing V5 visual groups. Uncertain surfaces HOLD.
SHIP_VISUAL_GROUPS = {
    "hull", "deck", "railings", "fittings", "masts", "sails", "rigging", "oars", "flags", "ornament"
}
WOOD = {"wood", "darkwood", "hull", "hull2", "deck", "decklight", "pine", "pale"}
CLOTH = {"sail", "sailshade", "sailbright"}


def ship_finish_role(group, material):
    """Conservative source labels; no color/height inference or motion authoring."""
    if group == "sails" and material in CLOTH:
        return "sail_cloth"
    if group in ("masts", "rigging", "fittings") and material == "rope":
        return "rope"
    if group in ("flags", "ornament"):
        return "review_decoration"
    if group == "rigging" and material in CLOTH:
        return "review_non_sail_cloth"
    if material not in WOOD:
        return "review_other"
    if group == "hull" and material in ("hull", "hull2", "darkwood"):
        return "hull_timber"
    if group == "hull":
        # Some source families put deck/fittings in a hull collection.
        return "review_hull_mixed_timber"
    return {
        "deck": "deck_timber", "railings": "trim_timber", "fittings": "fitting_timber",
        "masts": "mast_timber", "oars": "oar_timber",
    }.get(group, "review_other")


def uv0_state(doc, binary, attributes):
    """Read actual UV bounds; varied axes is not proof of valid UV island area."""
    ai = attributes.get("TEXCOORD_0")
    if ai is None:
        return "missing"
    try:
        if not isinstance(ai, int) or not 0 <= ai < len(doc.get("accessors", [])):
            return "unsupported"
        a = doc["accessors"][ai]
        if a["type"] != "VEC2" or "sparse" in a or a.get("extensions"):
            return "unsupported"
        vi = a["bufferView"]
        if not isinstance(vi, int) or not 0 <= vi < len(doc.get("bufferViews", [])):
            return "unsupported"
        v = doc["bufferViews"][vi]
        if v.get("buffer", 0) != 0 or v.get("extensions"):
            return "unsupported"
        fmt = {5126: "ff", 5121: "BB", 5123: "HH"}.get(a["componentType"])
        if fmt is None or (a["componentType"] != 5126 and not a.get("normalized")):
            return "unsupported"
        width = struct.calcsize("<" + fmt)
        voff, aoff = v.get("byteOffset", 0), a.get("byteOffset", 0)
        if voff < 0 or aoff < 0:
            return "unsupported"
        off = voff + aoff
        stride = v.get("byteStride", width)
        count = a["count"]
        end = off + (count - 1) * stride + width
        if count <= 0 or stride < width or off < 0 or end > len(binary):
            return "unsupported"
        if end > voff + v["byteLength"]:
            return "unsupported"
        lo = [math.inf, math.inf]
        hi = [-math.inf, -math.inf]
        for i in range(count):
            p = struct.unpack_from("<" + fmt, binary, off + i * stride)
            if not all(math.isfinite(x) for x in p):
                return "unsupported"
            for j in range(2):
                lo[j] = min(lo[j], p[j])
                hi[j] = max(hi[j], p[j])
        return "varied" if all(hi[j] - lo[j] > 1e-6 for j in range(2)) else "degenerate"
    except (KeyError, IndexError, TypeError, ValueError, struct.error):
        return "unsupported"


def texture_receipt(doc, binary, info):
    """Report bindings and embedded byte provenance without decoding/editing a map."""
    row = {"binding": info}
    try:
        ti = info["index"]
        if not isinstance(ti, int) or not 0 <= ti < len(doc.get("textures", [])):
            raise ValueError("texture index")
        tex = doc["textures"][ti]
        row["texture"] = tex
        ii = tex.get("source")
        if ii is None:
            row["image_status"] = "extension_or_unresolved"
            return row
        if not isinstance(ii, int) or not 0 <= ii < len(doc.get("images", [])):
            raise ValueError("image index")
        im = doc["images"][ii]
        row["image_index"] = ii
        if "bufferView" not in im:
            row["image_status"] = "external_or_unresolved"
            return row
        vi = im["bufferView"]
        if not isinstance(vi, int) or not 0 <= vi < len(doc.get("bufferViews", [])):
            raise ValueError("image bufferView index")
        bv = doc["bufferViews"][vi]
        offset, size = bv.get("byteOffset", 0), bv["byteLength"]
        if bv.get("buffer", 0) != 0 or offset < 0 or size <= 0 or offset + size > len(binary):
            row["image_status"] = "unresolved"
            return row
        row.update({"image_status": "embedded", "image_sha256": hashlib.sha256(binary[offset:offset + size]).hexdigest(),
                    "mime_type": im.get("mimeType"), "image_bytes": size})
    except (KeyError, IndexError, TypeError, ValueError):
        row["image_status"] = "unresolved"
    return row


def ship_finish_plan(path):
    """Read-only candidate plan for visual surface finishing, never a build command."""
    path = Path(path)
    raw = path.read_bytes()
    doc, binary = parse_glb(raw, str(path))
    # The existing V5 producer emits ship-id_role_material; support its filename
    # convention, but do not guess the role of an unnamespaced replacement mesh.
    ship = path.stem.removesuffix("-v5").removesuffix("-custom")
    prefix = ship + "_"
    rows, omitted = [], 0
    for mi, mesh in enumerate(doc.get("meshes", [])):
        name = mesh.get("name", "")
        group, sep, label = (name[len(prefix):].partition("_") if name.startswith(prefix) else ("", "", ""))
        if sep and group not in SHIP_VISUAL_GROUPS:
            omitted += len(mesh.get("primitives", []))
            continue
        for pi, primitive in enumerate(mesh.get("primitives", [])):
            mat_i = primitive.get("material")
            mats = doc.get("materials", [])
            material = mats[mat_i] if isinstance(mat_i, int) and 0 <= mat_i < len(mats) else {}
            pbr = material.get("pbrMetallicRoughness", {})
            attributes = primitive.get("attributes", {})
            mat_name = material.get("name", "").lower()
            role = ship_finish_role(group, mat_name) if sep and label.lower() == mat_name else "review_unverified_namespace_or_material"
            map_infos = {k: v for k, v in {
                "baseColorTexture": pbr.get("baseColorTexture"),
                "metallicRoughnessTexture": pbr.get("metallicRoughnessTexture"),
                "normalTexture": material.get("normalTexture"),
                "occlusionTexture": material.get("occlusionTexture"),
                "emissiveTexture": material.get("emissiveTexture"),
            }.items() if v is not None}
            # Uninterpreted extensions, vertex colors, or existing maps override
            # the automatic plan: retain source PBR rather than overwriting it.
            uv = uv0_state(doc, binary, attributes)
            if (map_infos or material.get("extensions") or pbr.get("metallicFactor", 1) > 0.5
                    or any(x > 0 for x in material.get("emissiveFactor", [0, 0, 0]))
                    or material.get("alphaMode", "OPAQUE") != "OPAQUE"):
                action = "preserve_existing_material_review"
            elif "COLOR_0" in attributes:
                action = "preserve_vertex_color_review"
            elif role.startswith("review_"):
                action = "manual_role_review"
            elif uv == "varied":
                action = "candidate_uv_texture_review"
            elif uv in ("missing", "degenerate"):
                # Godot ship_skin already uses ship-space projection. No UVs
                # are made or applied here. A future finish can use that path
                # instead of inventing a constant UV and pretending it has grain.
                action = "candidate_ship_space_projection_review"
            else:
                action = "manual_uv_review"
            rows.append({
                "mesh_index": mi, "primitive_index": pi, "mesh_name": name,
                "source_group": group or None, "material_index": mat_i,
                "material_name": material.get("name"), "role": role,
                "uv0": uv, "action": action,
                "base_color_factor": pbr.get("baseColorFactor", [1, 1, 1, 1]),
                "roughness_factor": pbr.get("roughnessFactor", 1),
                "metallic_factor": pbr.get("metallicFactor", 1),
                "alpha_mode": material.get("alphaMode", "OPAQUE"),
                "maps": {k: texture_receipt(doc, binary, v) for k, v in map_infos.items()},
                "material_extensions": sorted(material.get("extensions", {})),
            })
    # Canonical row order = primitive index, independent of node duplicates.
    counts = {}
    for row in rows:
        k = row["action"]
        counts[k] = counts.get(k, 0) + 1
    return {
        "schema": "vibe_ship_finish_plan_v1", "ship": ship, "source_file": path.name,
        "source_sha256": hashlib.sha256(raw).hexdigest(), "read_only": True,
        "runtime_verified": False, "source_maps_preserved": True,
        "review_required": True, "omitted_non_visual_groups": omitted,
        "action_counts": counts, "surfaces": rows,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("glb", nargs="+")
    ap.add_argument("--fix", action="store_true")
    ap.add_argument("--ship-finish-plan", action="store_true", help="read-only visual surface role/UV/PBR JSON; no repair or CI gate")
    ap.add_argument("--out", default="build/material-fixed")
    a = ap.parse_args()
    if a.ship_finish_plan:
        if a.fix:
            ap.error("--ship-finish-plan is read-only and cannot be combined with --fix")
        print(json.dumps([ship_finish_plan(p) for p in a.glb], ensure_ascii=False, indent=2))
        return
    risky = 0
    for path in a.glb:
        doc, binary = read_glb(path)
        rows = list(audit(doc, binary))
        risky += len(rows)
        for name, pi, m, kind, factor, mean in rows:
            print(f"ROBLOX_COLOR_LOSS {Path(path).name} {name}#{pi} mat={m} {kind} factor={[round(x, 3) for x in factor]}"
                  + (f" textureMean={mean}" if mean else ""))
        if a.fix and rows:
            n = fix(doc, binary)
            out = Path(a.out) / Path(path).name
            out.parent.mkdir(parents=True, exist_ok=True)
            write_glb(out, doc, binary)
            left = list(audit(*read_glb(out)))
            print(f"FIXED {out} materials={n} remaining={len(left)}")
    print(f"VIBE_MATERIAL_AUDIT files={len(a.glb)} risky={risky}")
    sys.exit(1 if risky and not a.fix else 0)


if __name__ == "__main__":
    main()

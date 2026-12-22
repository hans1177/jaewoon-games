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
"""
import argparse
import copy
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


def write_glb(path, doc, binary):
    while len(binary) % 4:
        binary.append(0)
    doc.setdefault("buffers", [{}])[0]["byteLength"] = len(binary)
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    out = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(binary))
    out += struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(binary), b"BIN\x00") + bytes(binary)
    Path(path).write_bytes(out)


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
    constant_uv_materials = set()
    for name, pi, m, kind, factor, _ in list(audit(doc, binary)):
        if m in fixed:
            continue
        pbr = doc["materials"][m]["pbrMetallicRoughness"]
        srgb = to_srgb(factor)
        if kind == "FACTOR_ONLY":
            constant_uv_materials.add(m)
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
        # Baking only changes texel colour, not coordinate mapping or sampling behavior.
        original_binding = copy.deepcopy(pbr.get("baseColorTexture", {}))
        original_texture = doc["textures"][original_binding["index"]] if original_binding else {}
        baked_texture = {"source": len(doc["images"]) - 1}
        if "sampler" in original_texture:
            baked_texture["sampler"] = original_texture["sampler"]
        doc.setdefault("textures", []).append(baked_texture)
        original_binding["index"] = len(doc["textures"]) - 1
        pbr["baseColorTexture"] = original_binding
        pbr["baseColorFactor"] = [1, 1, 1, pbr.get("baseColorFactor", [1, 1, 1, 1])[3]]
        fixed.add(m)
    # factor-only primitives may have no UVs: give them a constant UV so the solid texture samples
    for mesh in doc.get("meshes", []):
        for prim in mesh["primitives"]:
            m = prim.get("material")
            if m in constant_uv_materials and "TEXCOORD_0" not in prim["attributes"]:
                count = doc["accessors"][prim["attributes"]["POSITION"]]["count"]
                view = append(doc, binary, np.full((count, 2), 0.5, np.float32).tobytes(), 34962)
                doc["accessors"].append({"bufferView": view, "componentType": 5126, "count": count, "type": "VEC2"})
                prim["attributes"]["TEXCOORD_0"] = len(doc["accessors"]) - 1
    return len(fixed)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("glb", nargs="+")
    ap.add_argument("--fix", action="store_true")
    ap.add_argument("--out", default="build/material-fixed")
    a = ap.parse_args()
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

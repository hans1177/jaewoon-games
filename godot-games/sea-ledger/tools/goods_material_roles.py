#!/usr/bin/env python3
"""Optional Sea Ledger goods authoring material resolver. No runtime hooks or CI.
A material recipe references only pinned existing licensed map bytes. Extracting an
existing packed channel is optional and explicitly logged; missing maps remain absent.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path

MANIFEST = Path(__file__).with_name("goods_material_roles.json")

def _sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def _safe_source(root, relative):
    p = Path(relative)
    if p.is_absolute() or ".." in p.parts:
        raise ValueError("source path must be repo-relative")
    root = Path(root).resolve()
    target = (root / p).resolve()
    if root not in target.parents or not target.is_file():
        raise ValueError(f"missing or outside source root: {relative}")
    return target

def _finite_pair(value, name):
    if len(value) != 2 or any(not isinstance(x, (float, int)) or not math.isfinite(x) or x <= 0 for x in value):
        raise ValueError(f"{name}: expected two finite positive metres")
    return tuple(float(x) for x in value)

def load_manifest(path=MANIFEST):
    with Path(path).open(encoding="utf-8") as fh:
        data = json.load(fh)
    if data.get("version") != 1:
        raise ValueError("unknown material profile version")
    return data

def resolve_material(root, role, surface_m, *, tier="near", tile_m=None, manifest=None):
    """Resolve an optional recipe. Surface lengths and tile physical size are
    units supplied by the mesh author, not measured properties of a photo scan.
    U,V repeat counts align with axes defined in each role.
    """
    data = manifest if manifest is not None else load_manifest()
    cfg = data["roles"][role]
    budget = data["budgets"][tier]
    su, sv = _finite_pair(surface_m, "surface")
    tu, tv = _finite_pair(tile_m if tile_m is not None else cfg["suggested_tile_m"], "tile")
    maps = {}
    seen = set()
    for channel in ("base_color", "normal", "roughness", "metallic"):
        spec = cfg.get("maps", {}).get(channel)
        if spec is None or channel not in budget["keep_channels"]:
            maps[channel] = None
            continue
        source = data["sources"][spec["source"]]
        source_path = _safe_source(root, source["path"])
        if source["path"] not in seen and _sha(source_path) != source["sha256"]:
            raise ValueError(f"source hash changed: {source['path']}")
        seen.add(source["path"])
        maps[channel] = {**source, **spec, "max_resolution": budget["max_resolution"]}
    # Never silently misrepresent a neutral/tinted albedo as an externally
    # measured pigment, or iron/glass/ceramic scalar fallback as a texture.
    return {
        "role": role, "tier": tier, "maps": maps,
        "scalar": cfg["scalar"], "quality": cfg["quality"],
        "uv_repeat": [su / tu, sv / tv],
        "uv_axes": cfg["uv_axes"], "tile_m": [tu, tv],
        "max_resolution": budget["max_resolution"], "warning": cfg["warning"],
        "source_policy": "No fabricated maps; missing or tier-dropped entries remain null. Scalars are editable authoring defaults, not measured PBR values.",
    }

def export_maps(root, recipe, destination):
    """Optional offline map preparation. A fresh destination only; the
    source files are read-only. Uses actual source colour, actual tangent normal
    and actual packed roughness channel. Does not bake or generate extra maps.
    """
    from PIL import Image
    destination = Path(destination)
    destination.mkdir(parents=False, exist_ok=False)
    records = {}
    for channel, info in recipe["maps"].items():
        if info is None:
            records[channel] = None
            continue
        src = _safe_source(root, info["path"])
        if _sha(src) != info["sha256"]:
            raise ValueError(f"source hash changed: {info['path']}")
        with Image.open(src) as im:
            im.load()
            if tuple(info["size"]) != im.size or im.mode != info["mode"]:
                raise ValueError(f"unexpected source resolution: {src}")
            if "crop" in info:
                im = im.crop(tuple(info["crop"]))
            if info.get("component"):
                im = im.getchannel(info["component"])
            elif channel in ("roughness", "metallic"):
                im = im.convert("L")
            else:
                im = im.convert("RGB")
            before = im.size
            im.thumbnail((info["max_resolution"], info["max_resolution"]), Image.Resampling.LANCZOS)
            # Normal directions are vectors, not colours. Re-normalize after
            # downsampling only; source-resolution directions remain untouched.
            if channel == "normal" and im.size != before:
                pixels = []
                for pixel in im.getdata():
                    v = [(x / 127.5) - 1 for x in pixel]
                    ln = math.sqrt(sum(x*x for x in v))
                    pixels.append(tuple(round((x / ln + 1)*127.5) for x in v) if ln > 1e-8 else (128, 128, 255))
                im.putdata(pixels)
            out = destination / f"{channel}.png"
            im.save(out, optimize=True)
            records[channel] = {
                "file": out.name, "size": list(im.size), "sha256": _sha(out),
                "source": info["path"], "source_sha256": info["sha256"],
                "color_space": info["color_space"], "crop": info.get("crop"),
                "component": info.get("component"),
                "resampled": im.size != before,
            }
    receipt = {"recipe": recipe, "outputs": records, "visual_status": "source processing only, no rendered appearance approval"}
    (destination / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    return receipt

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="Sea Ledger project root")
    parser.add_argument("role")
    parser.add_argument("surface_u_m", type=float)
    parser.add_argument("surface_v_m", type=float)
    parser.add_argument("--tier", choices=("near","medium","far"), default="near")
    parser.add_argument("--tile-m", type=float, nargs=2)
    parser.add_argument("--export", type=Path, help="optional fresh output directory")
    args = parser.parse_args()
    plan = resolve_material(args.root, args.role, (args.surface_u_m,args.surface_v_m), tier=args.tier,tile_m=args.tile_m)
    result = export_maps(args.root, plan, args.export) if args.export else plan
    print(json.dumps(result, indent=2))

if __name__ == "__main__":
    main()


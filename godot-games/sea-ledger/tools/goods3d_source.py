"""Opt-in RGB-white art preprocessing for goods3d review. No TripoSR import."""
import hashlib
import io
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import binary_propagation

MODE_LEGACY = "legacy_alpha"
MODE_RGB = "rgb_white"
MATTE_VERSION = "border_near_white_4conn_v1"
WHITE_MIN = 245
WHITE_MAX_SPREAD = 8

class MatteHold(ValueError):
    """The source needs explicit reviewed alpha before model inference."""

def resolve_art(art_dir, gid, legacy_key, mode=MODE_LEGACY):
    """Legacy aliases unchanged. RGB mode uses exact ID filenames only."""
    if mode not in (MODE_LEGACY, MODE_RGB):
        raise ValueError("Unknown GOODS3D_SOURCE_MODE: " + str(mode))
    key = gid if mode == MODE_RGB else legacy_key(gid)
    if not isinstance(key, str) or not key or Path(key).name != key or key in (".", ".."):
        raise ValueError("Invalid goods ID")
    return Path(art_dir) / (key + ".png")

def file_hash(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def pixel_hash(im):
    return hashlib.sha256(im.mode.encode() + str(im.size).encode() + im.tobytes()).hexdigest()

def border_white_preview(im):
    """Only remove near-white pixels connected to outer edge, never largest component.
    This is a preview, not automatic segmentation approval. Shadows are retained.
    No white object, specular edge, or light shadow can be distinguished reliably
    from the matte without manual review. RGB values remain exactly unchanged.
    """
    if im.mode != "RGB":
        raise MatteHold("rgb_white explicit mode requires an actual RGB image")
    a = np.asarray(im)
    lo = a.min(axis=2)
    hi = a.max(axis=2)
    eligible = (lo >= WHITE_MIN) & ((hi - lo) <= WHITE_MAX_SPREAD)
    seeds = np.zeros(eligible.shape, dtype=bool)
    seeds[0, :] = eligible[0, :]
    seeds[-1, :] = eligible[-1, :]
    seeds[:, 0] |= eligible[:, 0]
    seeds[:, -1] |= eligible[:, -1]
    if not seeds.any():
        raise MatteHold("No near-white border seeds")
    bg = binary_propagation(seeds, structure=np.array([[0,1,0],[1,1,1],[0,1,0]],bool), mask=eligible)
    if bg.all() or not bg.any():
        raise MatteHold("Empty foreground or background")
    rgba = np.dstack((a, np.where(bg, 0, 255).astype(np.uint8)))
    return Image.fromarray(rgba, "RGBA")

def reviewed_rgb_source(src, review):
    """A positive receipt is explicit: exact source+matte SHA, reviewer and method.
    Missing/ambiguous/changed input holds *before inference*. The automatic
    near-white preview can be accepted only after explicit per-item visual review.
    An external manual alpha PNG preserves the user's own mask, not guessed shadows.
    """
    source_bytes = Path(src).read_bytes()
    source_sha = hashlib.sha256(source_bytes).hexdigest()
    if not isinstance(review,dict) or review.get("decision") != "accept":
        raise MatteHold("RGB white matte not accepted; inspect preview/manual alpha")
    if review.get("source_sha256") != source_sha or not isinstance(review.get("reviewer"), str) or not review["reviewer"].strip():
        raise MatteHold("RGB source hash/reviewer missing or mismatched")
    with Image.open(io.BytesIO(source_bytes)) as source:
        if source.mode != "RGB" or source.format != "PNG":
            raise MatteHold("rgb_white expects RGB original")
        im = source.copy()
    method = review.get("method")
    if method == MATTE_VERSION:
        rgba = border_white_preview(im)
    elif method == "manual_alpha":
        name = review.get("mask_file")
        if not isinstance(name, str) or Path(name).name != name or not name.lower().endswith(".png"):
            raise MatteHold("Manual alpha mask must be a sibling PNG filename")
        mask = Path(src).parent / name
        if mask.resolve().parent != Path(src).parent.resolve() or not mask.is_file() or mask.resolve() == Path(src).resolve():
            raise MatteHold("Invalid manual alpha mask path")
        mask_bytes = mask.read_bytes()
        if hashlib.sha256(mask_bytes).hexdigest() != review.get("mask_sha256"):
            raise MatteHold("Manual mask file hash mismatch")
        with Image.open(io.BytesIO(mask_bytes)) as alpha:
            if alpha.format != "PNG" or alpha.mode != "L" or alpha.size != im.size:
                raise MatteHold("Manual mask must be exact-size L PNG")
            rgba = im.convert("RGBA")
            rgba.putalpha(alpha.copy())
    else:
        raise MatteHold("Unknown matte method")
    if not np.any(np.asarray(rgba)[:,:,3] > 0) or np.all(np.asarray(rgba)[:,:,3] == 255):
        raise MatteHold("Empty foreground/background")
    ph = pixel_hash(rgba)
    if review.get("rgba_pixel_sha256") != ph:
        raise MatteHold("Reviewed matte pixel hash mismatch")
    return rgba, {"source_mode":MODE_RGB,"matte_method":method,"source_sha256":source_sha,"rgba_pixel_sha256":ph,
                  "matte_reviewer":review["reviewer"],"foreground_pixels":int(np.count_nonzero(np.asarray(rgba)[:,:,3])),
                  **({"manual_mask_sha256":review["mask_sha256"],"manual_mask_file":review["mask_file"]} if method == "manual_alpha" else {"white_min":WHITE_MIN,"white_max_spread":WHITE_MAX_SPREAD})}

def prepared_rgba(src, mode=MODE_LEGACY, approved=None):
    """Default exact legacy expression; no automatic alpha inference in legacy."""
    if mode == MODE_LEGACY:
        return Image.open(src).convert("RGBA"), None
    if mode != MODE_RGB:
        raise ValueError("Unknown GOODS3D_SOURCE_MODE")
    return reviewed_rgb_source(src,approved)

if __name__ == "__main__":
    # Preview only. This command deliberately cannot approve an asset.
    import argparse, json
    p = argparse.ArgumentParser(description="Preview border-connected RGB white matte; no inference.")
    p.add_argument("source")
    p.add_argument("output",help="new preview RGBA PNG")
    p.add_argument("--manual-mask",help="editable reviewed-size L PNG to preview instead")
    args = p.parse_args()
    src, out = Path(args.source), Path(args.output)
    if out.exists() or out.resolve() == src.resolve():
        p.error("Output already exists or is source; choose a new preview filename")
    raw = src.read_bytes()
    with Image.open(io.BytesIO(raw)) as source:
        if source.mode != "RGB" or source.format != "PNG":
            p.error("Source must be an RGB PNG")
        im = source.copy()
    rec = {"decision":"hold","reviewer":"","source_sha256":hashlib.sha256(raw).hexdigest()}
    if args.manual_mask:
        m = Path(args.manual_mask)
        if m.resolve().parent != src.resolve().parent or m.resolve() == src.resolve():
            p.error("Manual mask must be sibling of source")
        mb=m.read_bytes()
        with Image.open(io.BytesIO(mb)) as mask:
            if mask.format != "PNG" or mask.mode != "L" or mask.size != im.size:
                p.error("Need same-size L PNG manual mask")
            rgba = im.convert("RGBA")
            rgba.putalpha(mask.copy())
        rec.update(method="manual_alpha",mask_file=m.name,mask_sha256=hashlib.sha256(mb).hexdigest())
    else:
        rgba = border_white_preview(im)
        rec["method"] = MATTE_VERSION
    rgba.save(out,format="PNG")
    rec["rgba_pixel_sha256"] = pixel_hash(rgba)
    print(json.dumps(rec,indent=2))

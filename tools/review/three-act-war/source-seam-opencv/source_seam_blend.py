#!/usr/bin/env python3
"""Optional OpenCV FeatherBlender seam review on explicit source-owned atlas masks.

No inferred masks; no model/texture creation from missing source; no registration.
"""
import argparse, hashlib, json
from importlib.metadata import version, PackageNotFoundError
from pathlib import Path
import cv2
import numpy as np
from PIL import Image

OPENCV_VERSION = "4.13.0"
HEADLESS_WHEEL_VERSION = "4.13.0.92"
RGB_KEYS = ("base_rgb", "front_rgb", "other_rgb")
MASK_KEYS = ("front_visible", "other_visible", "locked", "front_eye", "front_brow", "front_lip")
ID_KEYS = tuple(f"{prefix}_{kind}" for prefix in ("base", "front", "other")
                for kind in ("chart", "material", "role"))
KEYS = set(RGB_KEYS + MASK_KEYS + ID_KEYS)

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def blend(arrays, blend_roles, sharpness=0.04):
    try:
        wheel_version = version("opencv-python-headless")
    except PackageNotFoundError:
        raise ValueError("exact pinned OpenCV headless package required")
    if cv2.__version__ != OPENCV_VERSION or wheel_version != HEADLESS_WHEEL_VERSION:
        raise ValueError("exact OpenCV 4.13.0 / 4.13.0.92 review core required")
    if set(arrays) != KEYS:
        raise ValueError("explicit RGB, per-view visibility/chart/material/semantic-role and feature ownership masks required")
    base = arrays["base_rgb"]
    if base.ndim != 3 or base.shape[-1] != 3 or not (1 <= base.shape[0] <= 2048 and 1 <= base.shape[1] <= 2048):
        raise ValueError("unsupported atlas dimensions")
    h, w = base.shape[:2]
    if (not isinstance(blend_roles, (list, tuple)) or not blend_roles
        or any(type(i) is not int or i < 0 for i in blend_roles)
        or not 0.01 <= sharpness <= 0.1):
        raise ValueError("explicit blendable non-feature semantic roles and bounded sharpness required")
    for k in RGB_KEYS:
        if arrays[k].shape != (h,w,3) or arrays[k].dtype != np.uint8:
            raise ValueError("exact uint8 RGB atlas arrays required")
    for k in MASK_KEYS:
        if arrays[k].shape != (h,w) or arrays[k].dtype != np.bool_:
            raise ValueError("explicit bool ownership/support masks required")
    for k in ID_KEYS:
        if arrays[k].shape != (h,w) or arrays[k].dtype != np.int32:
            raise ValueError("explicit int32 chart/material/semantic-role IDs required; -1 unknown")
    feature = arrays["front_eye"] | arrays["front_brow"] | arrays["front_lip"]
    if (any(not arrays[k].any() for k in ("front_eye","front_brow","front_lip"))
        or np.any(feature & ~arrays["front_visible"])
        or not np.array_equal(base[feature], arrays["front_rgb"][feature])):
        raise ValueError("measured front eye/brow/lip ownership not exact; preserve original and HOLD")
    protected = arrays["locked"] | feature
    eligible = (~protected & np.isin(arrays["base_role"], blend_roles)
                & (arrays["base_chart"] >= 0) & (arrays["base_material"] >= 0))
    def visible_view(prefix):
        mask = eligible & arrays[prefix+"_visible"]
        for kind in ("chart","material","role"):
            mask = mask & (arrays[prefix+"_"+kind] == arrays["base_"+kind])
        return mask
    fa, ob = visible_view("front"), visible_view("other")
    overlap = fa & ob
    if not overlap.any():
        raise ValueError("no explicit safe same-chart/material/semantic overlap; preserve original")
    result = base.copy()
    triples = np.stack([arrays["base_"+k][overlap] for k in ("chart","material","role")], axis=1)
    groups = np.unique(triples, axis=0)
    if len(groups) > 256:
        raise ValueError("too many overlap groups for bounded review; split exact reviewed charts")
    for chart, material, role in groups:
        group = ((arrays["base_chart"]==chart) & (arrays["base_material"]==material)
                 & (arrays["base_role"]==role))
        left, right = group & fa, group & ob
        both = left & right
        ys,xs=np.nonzero(left | right)
        y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1
        sl=np.s_[y0:y1,x0:x1]
        # Official OpenCV FeatherBlender weights each visible view. No multi-band
        # image pyramid across UV chart/semantic edges; copy only safe overlap.
        feather = cv2.detail_FeatherBlender(float(sharpness))
        feather.prepare((0,0,int(x1-x0),int(y1-y0)))
        for rgb, mask in ((arrays["front_rgb"],left),(arrays["other_rgb"],right)):
            feather.feed(np.ascontiguousarray(rgb[sl],dtype=np.int16),
                         np.ascontiguousarray(mask[sl].astype(np.uint8)*255),(0,0))
        merged, coverage = feather.blend(None,None)
        inside=both[sl]
        if not np.all(coverage[inside]>0):
            raise ValueError("OpenCV did not cover declared dual support")
        result[sl][inside]=np.clip(merged[inside],0,255).astype(np.uint8)
    if not np.array_equal(result[~overlap],base[~overlap]) or not np.array_equal(result[protected],base[protected]):
        raise ValueError("unexpected out-of-scope change")
    changed = np.any(result!=base,axis=2)
    return result, overlap, {"state":"REVIEW_SOURCE_SEAM_ONLY",
        "opencv_version":cv2.__version__, "opencv_headless_package":wheel_version, "opencv_core":"cv::detail::FeatherBlender",
        "sharpness":sharpness,"overlap_pixels":int(overlap.sum()),"changed_pixels":int(changed.sum()),
        "groups":int(len(groups)),"protected_pixels":int(protected.sum()),
        "front_feature_pixels":int(feature.sum()),"non_overlap_exact":True,
        "locked_front_features_exact":True,"unknown_or_mismatched_view_exact":True,
        "visual_approval":False,"game_registration":False,"production_activation":False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--input",type=Path,required=True,help="exact NPZ maps; no auto masking")
    p.add_argument("--manifest",type=Path,required=True,help="explicit mask provenance and NPZ SHA")
    p.add_argument("--source",type=Path,help="required exact original for non-synthetic source review")
    p.add_argument("--out",type=Path,required=True,help="new output directory only")
    a=p.parse_args()
    try:
        m=json.loads(a.manifest.read_text())
        if (m.get("scope") not in ("SYNTHETIC_FIXTURE_ONLY","EXPLICIT_SOURCE_REVIEW_MASKS")
            or m.get("input_sha256")!=sha(a.input)
            or (m["scope"]=="EXPLICIT_SOURCE_REVIEW_MASKS" and (
                not isinstance(m.get("source_sha256"),str)
                or len(m["source_sha256"])!=64
                or any(c not in "0123456789abcdef" for c in m["source_sha256"])
                or m.get("semantic_mask_status")!="REVIEWED_SOURCE_MASKS_ONLY"
                or a.source is None or sha(a.source)!=m["source_sha256"]))):
            raise ValueError("explicit source mask provenance/pin missing; no inferred masks")
        with np.load(a.input,allow_pickle=False) as d:
            if set(d.files)!=KEYS:
                raise ValueError("explicit dual-view semantic arrays missing; HOLD")
            arrays={k:d[k] for k in d.files}
        result, _, r=blend(arrays,m["blend_roles"],m.get("sharpness",0.04))
        a.out.mkdir(parents=True,exist_ok=False)
        image=a.out/"review_atlas.png"
        Image.fromarray(result).save(image)
        r.update(scope=m["scope"],source_sha256=m.get("source_sha256"),
                 input_sha256=sha(a.input),manifest_sha256=sha(a.manifest),
                 output_png_sha256=sha(image),tool_sha256=sha(__file__),
                 note="Explicit overlap masks are supplied, not inferred or independently authenticated. No appearance approval.")
        (a.out/"receipt.json").write_text(json.dumps(r,indent=2)+"\n")
        print(json.dumps(r))
    except (ValueError,OSError,KeyError,cv2.error) as exc:
        print("HOLD:",str(exc))
        return 2
    return 0
if __name__=="__main__": raise SystemExit(main())

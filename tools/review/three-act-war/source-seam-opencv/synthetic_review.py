#!/usr/bin/env python3
"""Synthetic numeric fixture only (no art and no actual character atlas)."""
import hashlib, json
from pathlib import Path
import numpy as np
from source_seam_blend import blend

h,w=32,64
x=np.broadcast_to(np.arange(w),(h,w))
front=np.full((h,w,3),80,dtype=np.uint8)
other=np.full((h,w,3),150,dtype=np.uint8)
base=np.where((x<32)[...,None],front,other).astype(np.uint8)
front_visible=x<48
other_visible=x>=16
eye=np.zeros((h,w),bool);eye[2:4,28:35]=True
brow=np.zeros((h,w),bool);brow[5:7,27:36]=True
lip=np.zeros((h,w),bool);lip[8:10,29:35]=True
locked=np.zeros((h,w),bool);locked[12:14,31:34]=True
features=eye|brow|lip
base[features]=front[features]
arrays={"base_rgb":base,"front_rgb":front,"other_rgb":other,
        "front_visible":front_visible,"other_visible":other_visible,"locked":locked,
        "front_eye":eye,"front_brow":brow,"front_lip":lip}
for prefix in ("base","front","other"):
    for kind in ("chart","material","role"):
        arrays[prefix+"_"+kind]=np.full((h,w),1,dtype=np.int32)
# Explicit mismatch in each identity + no visible support. Never alter these pixels.
arrays["other_chart"][16:18,24:30]=2
arrays["other_material"][18:20,24:30]=2
arrays["other_role"][20:22,24:30]=2
arrays["other_visible"][22:24,24:30]=False
arrays["base_chart"][24:26,24:30]=-1
result,overlap,r=blend(arrays,[1])
assert np.array_equal(result[~overlap],base[~overlap])
assert np.array_equal(result[features|locked],base[features|locked])
assert np.array_equal(result[16:26,24:30],base[16:26,24:30])
allowed_rows=overlap[:,31]&overlap[:,32]
def edge(im):
    a=im.astype(np.int16)
    return float(np.abs(a[allowed_rows,31]-a[allowed_rows,32]).mean())
before,after=edge(base),edge(result)
assert before==70 and after<before and r["changed_pixels"]>0
missing=dict(arrays);del missing["front_lip"]
try: blend(missing,[1])
except ValueError: missing_hold=True
else: raise AssertionError("missing semantic feature mask was not held")
bad={k:v.copy() for k,v in arrays.items()};bad["base_rgb"][features]=150
try: blend(bad,[1])
except ValueError: owner_hold=True
else: raise AssertionError("front feature ownership altered")
none={k:v.copy() for k,v in arrays.items()};none["other_visible"][:]=False
try: blend(none,[1])
except ValueError: overlap_hold=True
else: raise AssertionError("nonoverlap was not held")
def rawsha(a):
    return hashlib.sha256(a.tobytes()).hexdigest()
r.update({"scope":"SYNTHETIC_FIXTURE_ONLY","seam_boundary_column_pair":[31,32],
    "eligible_rows_for_edge_metric":int(allowed_rows.sum()),
    "mean_abs_rgb_discontinuity_before":before,"mean_abs_rgb_discontinuity_after":after,
    "baseline_rgb_bytes_sha256":rawsha(base),"output_rgb_bytes_sha256":rawsha(result),
    "missing_feature_mask_held":missing_hold,"changed_front_ownership_held":owner_hold,
    "missing_source_overlap_held":overlap_hold,"actual_character_atlas":"HOLD_MISSING_SEMANTIC_PER_VIEW_MASKS",
    "tool_sha256":hashlib.sha256(Path(__file__).with_name("source_seam_blend.py").read_bytes()).hexdigest()})
print(json.dumps(r,indent=2,sort_keys=True))

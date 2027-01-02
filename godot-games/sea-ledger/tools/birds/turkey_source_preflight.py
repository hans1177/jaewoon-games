"""Turkey orthographic intake preflight; no geometry, no production approval.
Geometry-independent numeric foot guard and panel-specific visual classification.
The known rejected canary is immutable, not silently replaced or deleted.
"""
import hashlib, re
from pathlib import Path

REJECTED_SOURCE = "ce8dd6612b9cb8a7be56653ec4a14374ce2a7cce89e9ff7116cc75eb7d082326"
REJECTED_RIG = "0a4b522160fa5b729e647efecd67651c9e3bdb6622347527cd3e95b5ce404e3d"
REJECTED_RECEIPT = "88699c2a99441d7998951e8e79568baceb5fb681d5c57b586131bd648413f5c2"
VERSION = "turkey-panel-preflight-v2"
# Ask each crop alone, avoiding a compound YES question and positional bias.
PANELS = (
    ("side", (0, 0, 384, 512), "LEFT_PROFILE",
     "Classify this turkey image. LEFT_PROFILE means a true orthographic side view, beak pointing to the viewer's LEFT, wings folded, complete feet and tail visible. RIGHT_OR_OBLIQUE means beak right or three-quarter view. INCOMPLETE means any missing feet or tail or uncertain angle. Answer one exact token: LEFT_PROFILE, RIGHT_OR_OBLIQUE, INCOMPLETE."),
    ("front", (384, 0, 768, 256), "FRONT_COMPLETE",
     "Classify this turkey image. FRONT_COMPLETE means head-on orthographic frontal view with both whole feet and their spread toes visible below both legs. STUMPS_OR_CROP means even one foot or toe group is absent, legs stop abruptly, or cropped. OTHER means not a straight front view or uncertainty. Answer one exact token: FRONT_COMPLETE, STUMPS_OR_CROP, OTHER."),
    ("dorsal", (384, 256, 768, 512), "OVERHEAD_SPREAD",
     "Classify this turkey image. OVERHEAD_SPREAD means camera directly OVER the bird looking DOWN, head visible, both wings extended sideways and both complete flight feather fans visible; tail is separate from the two wings. REAR_TAIL means camera behind an upright turkey with one fanned tail, folded wings or dangling feet. OTHER means any missing required part, ambiguous angle, or uncertainty. Answer one exact token: OVERHEAD_SPREAD, REAR_TAIL, OTHER."),
)
def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def front_toe_guard(front):
    """Reject only double narrow terminal stumps; ambiguous silhouettes defer to vision.
    Ratio uses foreground span, not anatomical ground truth.
    """
    import numpy as np
    a=np.asarray(front.convert("RGB"),dtype=np.float32)
    edge=np.concatenate((a[:5].reshape(-1,3),a[-5:].reshape(-1,3),
                         a[:,:5].reshape(-1,3),a[:,-5:].reshape(-1,3)))
    m=np.abs(a-np.median(edge,axis=0)).max(2)>35
    yy,xx=np.where(m)
    if not len(yy):return {"status":"AMBIGUOUS","reason":"empty"}
    a=m[yy.min():yy.max()+1,xx.min():xx.max()+1]
    h,w=a.shape
    if h<100 or w<60:return {"status":"AMBIGUOUS","reason":"small"}
    halves=[]
    for half in (a[:,:w//2],a[:,w//2:]):
        spans=[]
        for row in half:
            k=np.flatnonzero(row);spans.append(int(k[-1]-k[0]+1) if len(k) else 0)
        shaft=float(np.median(spans[int(h*.88):int(h*.94)]))
        tip=max(spans[int(h*.94):],default=0)
        halves.append({"shaft_median":shaft,"tip_max":tip})
    # Both tips must be very narrow and narrower than the adjacent leg region.
    rejected=all(x["shaft_median"]>=5 and 0<x["tip_max"]<=.075*w
                 and x["tip_max"]<=.75*x["shaft_median"] for x in halves)
    return {"status":"REJECT" if rejected else "NOT_REJECTED",
            "bbox_width":w,"bbox_height":h,"halves":halves,
            "reason":"both_front_foot_tips_narrow_without_toe_spread" if rejected else None}

def numeric_preflight(src):
    from PIL import Image
    with Image.open(src) as image:
        if image.size!=(768,512) or image.format!="PNG":
            raise ValueError("turkey preflight expects exact 768x512 PNG")
        guard=front_toe_guard(image.crop(PANELS[1][1]))
    digest=sha(src)
    reasons=[]
    if digest==REJECTED_SOURCE:
        reasons.extend(["known_side_right_oblique","known_front_feet_absent","known_dorsal_rear_tail_not_overhead"])
    if guard["status"]=="REJECT":reasons.append(guard["reason"])
    return {"version":VERSION,"source_sha256":digest,"front_toe_guard":guard,
            "reasons":reasons,"status":"REJECT" if reasons else "NEEDS_PANEL_SEMANTICS"}

def accepted_semantics(data):
    """Only new, explicit per-panel classifications count as a source-attempt result."""
    if (not isinstance(data,dict) or data.get("version")!=VERSION or data.get("answer")!="YES"
        or data.get("provider")!="local_llama_cpp" or data.get("model")!="gemma-3-4b-it-Q4_K_M"
        or any(not re.fullmatch("[0-9a-f]{64}",str(data.get(k,""))) for k in ("model_sha256","projector_sha256"))):
        return False
    numeric=data.get("numeric_preflight",{})
    if numeric.get("status")!="NEEDS_PANEL_SEMANTICS" or numeric.get("reasons")!=[]:
        return False
    entries=data.get("panels",[])
    return isinstance(entries,list) and len(entries)==len(PANELS) and all(
        isinstance(row,dict) and row.get("panel")==name and row.get("answer")==wanted
        and row.get("prompt")==prompt and re.fullmatch("[0-9a-f]{64}",str(row.get("crop_sha256",""))) is not None
        for row,(name,box,wanted,prompt) in zip(entries,PANELS))

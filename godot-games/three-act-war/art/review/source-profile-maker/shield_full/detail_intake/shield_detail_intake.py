#!/usr/bin/env python3
"""Shield source-detail intake; never builds, registers, or grants visual approval."""
import argparse, hashlib, json, pathlib, re
from PIL import Image

SOURCE_SHA = "a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6"
REQUIRED = {"face_front": (184, 212), "face_side": (184, 212),
            "hand_left": (132, 196), "hand_right": (132, 196)}
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def evaluate(original, manifest_path):
    result = {"asset_id":"shield","visual_approval":False,"game_registration":False,
              "production_activation":False,"status":"HOLD_SOURCE_DETAIL_REQUIRED"}
    try:
        if sha(original) != SOURCE_SHA:
            raise ValueError("canonical original SHA mismatch")
        with Image.open(original) as im:
            if im.size != (1536, 1024): raise ValueError("canonical original size mismatch")
        if not manifest_path or not manifest_path.is_file():
            raise ValueError("high-resolution supplement manifest missing")
        data=json.loads(manifest_path.read_text())
        if data.get("asset_id") != "shield" or data.get("canonical_original_sha256") != SOURCE_SHA:
            raise ValueError("supplement profile not bound to exact shield source")
        if data.get("provenance") not in ("user_provided","generated_source_conditioned"):
            raise ValueError("explicit provenance required; not independently authenticated by this gate")
        regions=data.get("regions")
        if not isinstance(regions,dict) or set(regions)!=set(REQUIRED):
            raise ValueError("exact four source views required")
        root=manifest_path.parent.resolve()
        details={}; used=[]
        for name, minimum in REQUIRED.items():
            entry=regions[name]
            rel=pathlib.Path(entry["file"])
            if rel.is_absolute() or ".." in rel.parts: raise ValueError("unsafe source path")
            source=(root/rel).resolve()
            if root not in source.parents or not source.is_file(): raise ValueError("source file missing/outside manifest directory")
            digest=entry.get("sha256","")
            if not re.fullmatch("[a-f0-9]{64}",digest) or sha(source)!=digest:
                raise ValueError("supplement SHA mismatch: "+name)
            if digest == SOURCE_SHA: raise ValueError("existing source is not a distinct supplement")
            if entry.get("native_detail_origin") != "not_upscaled":
                raise ValueError("native detail origin declaration missing: "+name)
            with Image.open(source) as im:
                if im.format != "PNG" or im.mode not in ("RGB","RGBA"): raise ValueError("expected original RGB/RGBA PNG")
                im.verify()
            with Image.open(source) as im:
                size=im.size
            rect=entry["rect"]
            if len(rect)!=4 or any(type(v)!=int for v in rect): raise ValueError("invalid crop rectangle")
            x0,y0,x1,y1=rect; w=x1-x0; h=y1-y0
            if not (0<=x0<x1<=size[0] and 0<=y0<y1<=size[1]): raise ValueError("crop outside pixels")
            if w<minimum[0] or h<minimum[1]: raise ValueError("insufficient declared crop pixel dimensions: "+name)
            for prev_digest, (a,b,c,d) in used:
                if digest==prev_digest and min(x1,c)>max(x0,a) and min(y1,d)>max(y0,b):
                    raise ValueError("overlapping source regions")
            used.append((digest,rect))
            details[name]={"sha256":digest,"rect":rect,"crop_size":[w,h],"image_size":size}
        result.update(status="HOLD_SOURCE_ALIGNMENT_REVIEW",regions=details,
                      note="File binding and dimensions only. Native detail/orientation/anatomic identity and source mask require actual visual assessment; no claim that declared non-upscaled art is independently verified. No material/mesh processing enabled.")
    except (OSError,ValueError,KeyError,TypeError,AttributeError) as exc:
        result["reason"]=str(exc)
    return result
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--original",type=pathlib.Path,required=True)
    p.add_argument("--manifest",type=pathlib.Path)
    args=p.parse_args()
    result=evaluate(args.original,args.manifest)
    print(json.dumps(result,indent=2))
    return 0 if result["status"]=="HOLD_SOURCE_ALIGNMENT_REVIEW" else 2
if __name__=="__main__":
    raise SystemExit(main())


#!/usr/bin/env python3
"""Image-derived bounded landmark refinement and quantitative multi-view report.

The source is the user's own three-view sheet. Foreground silhouettes are measured
from visible pixels. Species anatomy priors disambiguate body edges from thin fins,
and uncertain/occluded anchors retain the prior. This is not general image-to-3D
reconstruction; it does not infer hidden anatomy or certify printability.
"""
import argparse,json,struct
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_closing,binary_fill_holes,label

def extract_views(image):
    rgb=np.asarray(Image.open(image).convert("RGB"),dtype=np.float32)/255 if isinstance(image,(str,Path)) else image
    h,w=rgb.shape[:2]
    border=np.vstack((rgb[:5].reshape(-1,3),rgb[-5:].reshape(-1,3),rgb[:,:5].reshape(-1,3),rgb[:,-5:].reshape(-1,3)))
    bg=np.median(border,axis=0)
    # Generated sheets have a nearly neutral, uniform backdrop; preserve fish colors.
    mask=np.max(np.abs(rgb-bg),axis=2)>.060
    mask=binary_fill_holes(binary_closing(mask,iterations=3))
    labels,n=label(mask)
    count=np.bincount(labels.ravel());count[0]=0
    active=np.argsort(count)[-3:]
    views=[]
    for k in active:
        yy,xx=np.where(labels==k)
        if len(yy)<1000:raise ValueError("insufficient separated foreground; keep existing anatomy profile")
        views.append((float(yy.mean()),labels==k))
    views.sort(key=lambda r:r[0])
    # Verify three panels actually occupy side, top and front zones, not fragments.
    if not (views[0][0]<h*.42 and views[1][0]>h*.36 and views[1][0]<h*.74 and views[2][0]>h*.67):
        raise ValueError("uncertain view separation; retain anatomical profile")
    return dict(zip(("side","top","front"),[v[1] for v in views]))

def refine_profiles(rgb,x,up,dn,tl,tr,delta=9):
    """Measure visible body boundaries near anatomical anchors; bounded, explicit fallback."""
    try:views=extract_views(rgb)
    except ValueError as exc:
        return [np.asarray(z,float) for z in (up,dn,tl,tr)],{"mode":"prior_only","reason":str(exc),"accepted":0,"anchors":4*len(x)}
    refined=[];rows=[]
    for name,view,prior,upper in [("side_up","side",up,True),("side_down","side",dn,False),("top_left","top",tl,True),("top_right","top",tr,False)]:
        values=[]
        mask=views[view]
        for px,expected in zip(x,prior):
            edges=[]
            for col in range(max(0,int(px)-4),min(mask.shape[1],int(px)+5)):
                ys=np.flatnonzero(mask[:,col])
                if len(ys)>5:edges.append(float(ys[0] if upper else ys[-1]))
            candidate=float(np.median(edges)) if edges else None
            mad=float(np.median(np.abs(np.asarray(edges)-candidate))) if edges else None
            ok=bool(len(edges)>=5 and mad<=4 and abs(candidate-expected)<=delta)
            # Visible and near-prior; use measured boundary, limited to a 5px correction.
            val=float(expected+np.clip((candidate-expected)*.75,-5,5)) if ok else float(expected)
            rows.append({"boundary":name,"x":float(px),"prior":float(expected),"observed":candidate,"medianAbsDev":mad,"used":ok,"result":val,"reason":"visible_near_anchor" if ok else "occluded_or_uncertain"})
            values.append(val)
        refined.append(np.array(values))
    # Keep positive thickness; if correction collapses an endpoint, restore its original.
    for a,b,oa,ob in [(0,1,up,dn),(2,3,tl,tr)]:
        bad=refined[b]-refined[a]<1
        refined[a][bad]=np.asarray(oa)[bad];refined[b][bad]=np.asarray(ob)[bad]
    return refined,{"mode":"bounded_visible_profile","accepted":sum(r["used"] for r in rows),"anchors":len(rows),"maxCorrectionPixels":max(abs(r["result"]-r["prior"]) for r in rows),"rows":rows}

def mesh_geometry(path):
    b=Path(path).read_bytes();size=struct.unpack_from("<I",b,12)[0];doc=json.loads(b[20:20+size]);raw=b[28+size:]
    def read(i):
        a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]];dt={5126:"<f4",5123:"<u2",5125:"<u4"}[a["componentType"]];n={"SCALAR":1,"VEC3":3}[a["type"]]
        return np.frombuffer(raw,dtype=dt,count=a["count"]*n,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,n)
    p=[];t=[];offset=0
    for mesh in doc["meshes"]:
        for q in mesh["primitives"]:
            pos=read(q["attributes"]["POSITION"]);tri=read(q["indices"]).reshape(-1,3)
            p.append(pos);t.append(tri+offset);offset+=len(pos)
    return np.concatenate(p),np.concatenate(t)

def silhouette_report(image,model):
    views=extract_views(image);p,t=mesh_geometry(model);out={}
    for name,(ix,iy,sx,sy) in {"side":(2,1,-1,-1),"top":(2,0,-1,1),"front":(0,1,1,-1)}.items():
        m=views[name];yy,xx=np.where(m);bbox=(int(xx.min()),int(yy.min()),int(xx.max())+1,int(yy.max())+1)
        ref=m[bbox[1]:bbox[3],bbox[0]:bbox[2]]
        rw,rh=ref.shape[1],ref.shape[0]
        xy=p[:,[ix,iy]]*np.array([sx,sy]);mn=xy.min(0);mx=xy.max(0);wh=mx-mn
        # Preserve aspect for dimensions separately, compare normalized silhouette in
        # a square raster to isolate shape from independently scaled source panels.
        uv=(xy-mn)/np.maximum(wh,1e-9)*255
        canvas=Image.new("L",(256,256),0);d=ImageDraw.Draw(canvas)
        for face in t:d.polygon([tuple(q) for q in uv[face]],fill=255)
        actual=np.asarray(canvas)>127
        reference=np.asarray(Image.fromarray(ref).resize((256,256),Image.Resampling.NEAREST))>0
        iou=float(np.count_nonzero(actual&reference)/max(1,np.count_nonzero(actual|reference)))
        flip=float(np.count_nonzero(actual&reference[:,::-1])/max(1,np.count_nonzero(actual|reference[:,::-1])))
        out[name]={"sourcePanelBounds":bbox,"sourceAspect":rw/rh,"modelAspect":float(wh[0]/wh[1]),"normalizedSilhouetteIoU":iou,"mirroredIoU":flip,"aspectRelativeError":float(abs(wh[0]/wh[1]-rw/rh)/(rw/rh))}
    return out

if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("reference");p.add_argument("model")
    a=p.parse_args();print(json.dumps(silhouette_report(a.reference,a.model),indent=2))

#!/usr/bin/env python3
"""Shared exact-source sirenian body, paired pectorals, fork or round paddle."""
import argparse,hashlib,json,math
from pathlib import Path
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def produce(reference,out,species,lod,profiles):
    import numpy as np
    from PIL import Image
    from scipy.ndimage import label
    from scipy.interpolate import PchipInterpolator
    import baleen_family as common
    common.load_deps()
    core=common.core
    cfg=json.loads(Path(profiles).read_text());p=cfg["profiles"][species]
    if cfg["schema"]!="sea-ledger-sirenian-profiles-v1" or sha(reference)!=p["source_sha256"] or reference.stat().st_size!=p["source_bytes"]:raise ValueError("exact source mismatch")
    im=Image.open(reference)
    if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("source format")
    rgb=np.asarray(im);bg=np.median(rgb[:8,:8].reshape(-1,3),0);masks=[];bounds=[]
    for y0,y1 in p["views"]:
        m=np.max(abs(rgb[y0:y1].astype(float)-bg),2)>25;labels,n=label(m);counts=np.bincount(labels.ravel());m=labels==(np.argmax(counts[1:])+1)
        yy,xx=np.nonzero(m);bounds.append([int(xx.min()),int(yy.min()+y0),int(xx.max()),int(yy.max()+y0)]);masks.append(m)
    if bounds!=p["bounds"]:raise ValueError("source component drift")
    def edge(panel,upper,occ):
        start=p["side0"] if panel==0 else p["top0"];length=p["side_length"] if panel==0 else p["top_length"];end=start+p["umax"]*length
        xs=[];ys=[]
        for x in range(int(start),int(end)+1):
            if any(a<=x<=b for a,b in occ):continue
            q=np.flatnonzero(masks[panel][:,x])
            if len(q):xs.append(x);ys.append(int(q[0 if upper else -1]+p["views"][panel][0]))
        if len(xs)<100:raise ValueError("insufficient visible source")
        if xs[0]>start:xs.insert(0,start);ys.insert(0,ys[0])
        if xs[-1]<end:xs.append(end);ys.append(ys[-1])
        return PchipInterpolator(xs,ys),len(xs)
    pairs=[edge(0,True,[]),edge(0,False,p["side_lower_occlusion"]),edge(1,True,p["top_occlusion"]),edge(1,False,p["top_occlusion"])]
    pr=[x[0] for x in pairs];counts=[x[1] for x in pairs]
    def param(u,pr):return common.params(u,pr,p)
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=p["umax"]:return False
        yc,yr,xr=param(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
    axial=[.06,.22,.38,.53,.65,p["umax"]-.055,p["umax"]-.005]
    def skin(u):
        if u<=axial[0]:return [1,0,0,0],[1.,0,0,0]
        i=min(len(axial)-2,max(0,int(np.searchsorted(axial,u)-1)));t=float(np.clip((u-axial[i])/(axial[i+1]-axial[i]),0,1));t=t*t*(3-2*t)
        return [i+1,i+2,0,0],[1-t,t,0,0]
    bones=[("root",None,[0,0,0])]
    for i,u in enumerate(axial):
        yc,_,_=param(u,pr);bones.append((("head","body","spine_1","spine_2","peduncle","tail_base","tail")[i],i,[0,yc,.5-u]))
    rp=p["pect_root_u"];bones.extend([("pectoral_l",2,[-p["pect_span_root"],p["pect_root_y"],.5-rp]),("pectoral_r",2,[p["pect_span_root"],p["pect_root_y"],.5-rp])])
    tail_y=param(p["umax"],pr)[0]
    if p["tail_kind"]=="forked":
        bones.extend([("fluke_l",7,[-.012,tail_y,.5-p["umax"]]),("fluke_r",7,[.012,tail_y,.5-p["umax"]])])
    elif p["tail_kind"]=="rounded":
        bones.append(("fluke_paddle",7,[0,tail_y,.5-p["umax"]]))
    else:raise ValueError("unsupported tail")
    def pect(q,sign):
        u=(q[0]-p["top0"])/p["top_length"];span=abs(q[1]-p["top_center"])/p["top_length"];f=float(np.clip((span-p["pect_span_root"])/(p["pect_span_tip"]-p["pect_span_root"]),0,1))
        x=sign*max(0,span-p["pect_root_inset"]*(1-f));y=p["pect_root_y"]+(p["pect_tip_y"]-p["pect_root_y"])*f
        return np.array([x,y,.5-u])
    def tail(q):
        u=(q[0]-p["top0"])/p["top_length"];span=(q[1]-p["top_center"])/p["top_length"]
        return np.array([span,tail_y,.5-u])
    def fin(name,o,proj,t,b):return name,core.fin(name,o,proj,(0,1,0),t,b,pr,lod,inside,skin,(p["pect_span_root"],.065))
    fins=[fin("pectoral_l",p["pectoral"],lambda q:pect(q,-1),p["pect_thickness"],8),fin("pectoral_r",p["pectoral"],lambda q:pect(q,1),p["pect_thickness"],9)]
    if p["tail_kind"]=="forked":
        fins.extend([fin("fluke_l",p["tail_l"],tail,p["tail_thickness"],10),fin("fluke_r",p["tail_r"],tail,p["tail_thickness"],11)])
    else:fins.append(fin("fluke_paddle",p["tail_paddle"],tail,p["tail_thickness"],10))
    body=core.body(pr,lod,param,p["umax"],skin)
    clips={k:(dur*p["motion_time"],cyc,amp*p["motion_amp"],trn*.75,pitch*.7,loop) for k,(dur,cyc,amp,trn,pitch,loop) in core.CLIPS.items()}
    out.mkdir(parents=True,exist_ok=False);tex,ft=common.bake(rgb,pr,p,bg,out)
    bodytex=out/"sirenian_body.png";fintex=out/"sirenian_fins.png";tex.rename(bodytex);ft.rename(fintex)
    glb,met=core.export_candidate(out,bodytex,fintex,{"key":p["key"]},bones,body,fins,species,clips)
    # Existing GLB exporter uses a cetacean-oriented display mesh name only;
    # geometry has exactly the sirenian topology named in the receipt.
    rec={"schema":"sea-ledger-sirenian-producer-v1","species":species,"asset_key":p["key"],"lod":lod,"source_sha256":sha(reference),"source_git_blob":p["source_git_blob"],"profile_sha256":sha(Path(profiles)),"panel_bounds":bounds,"visible_edge_samples":counts,"tail_kind":p["tail_kind"],"geometry":met,"triangles":sum(x["triangles"] for x in met.values()),"bone_count":len(bones),"clips":list(clips),"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"texture_sha256":{"body":sha(bodytex),"fins":sha(fintex)},"source_limitations":["OCCLUDED_BODY_EDGE_INTERPOLATION","CREATIVE_SOURCE_NOT_SCAN","VENTRAL_NOT_OBSERVED","SIDE_TAIL_OBLIQUE","FRONT_PROPORTIONS_UNMEASURED","FIN_THICKNESS_INFERRED"],"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--species",required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profiles",type=Path,default=Path(__file__).with_name("sirenian_family_profiles.json"));q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.species,q.lod,q.profiles)))

#!/usr/bin/env python3
"""Source-specific odobenid candidate on existing closed pinniped loft.
No source alias, no active placement or inferred scientific species claim."""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import label
import cetacean_generator as core
import baleen_family as base
import pinniped_family as pinniped

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def source_edges(rgb,p):
    # Rectangular panels overlap vertically (top fore paw vs front head);
    # separate the actual connected silhouettes rather than crop the visible paw.
    bg=np.median(rgb[:8,:8].reshape(-1,3),0)
    lab,num=label(np.max(abs(rgb.astype(float)-bg),2)>25)
    components=[]
    for k in range(1,num+1):
        yy,xx=np.where(lab==k)
        if len(xx)>1000:components.append((int(yy.min()),len(xx),[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())],k))
    components.sort()
    if [a[2] for a in components]!=p["bounds"] or [a[1] for a in components]!=p["component_pixels"]:
        raise ValueError("walrus exact component silhouette mismatch")
    def edge(panel,upper,occlusion,end_override=None):
        start=p["side0"] if panel==0 else p["top0"]
        length=p["side_length"] if panel==0 else p["top_length"]
        end=start+p["umax"]*length
        ci=components[panel][3];xx=[];yy=[]
        for x in range(int(start),int(math.floor(end))+1):
            if any(a<=x<=b for a,b in occlusion):continue
            hits=np.flatnonzero(lab[:,x]==ci)
            if len(hits):
                xx.append(x);yy.append(int(hits[0] if upper else hits[-1]))
        if len(xx)<100:raise ValueError("walrus visible body contour unavailable")
        if end_override is not None:xx.append(end);yy.append(end_override)
        elif xx[-1]<end:xx.append(end);yy.append(yy[-1])
        if xx[0]>start:xx.insert(0,start);yy.insert(0,yy[0])
        return PchipInterpolator(xx,yy),len(xx)
    pairs=[edge(0,True,[]),edge(0,False,p["side_lower_occlusion"]),
           edge(1,True,p["top_occlusion"],p["top_end"][0]),edge(1,False,p["top_occlusion"],p["top_end"][1])]
    return [a[0] for a in pairs],[a[2] for a in components],[a[1] for a in pairs],bg,lab,[a[3] for a in components]

def source_fit(p,geometry,labels,ids):
    # Orthographic source-plane silhouette measurement, not independent
    # rendered visual approval; compare predicted shape to both observed panels.
    out={}
    for panel,component in zip(("side","top"),ids[:2]):
        im=Image.new("1",(1254,1254));dr=ImageDraw.Draw(im)
        for mesh in geometry:
            pos,tri=mesh[:2]
            if panel=="side":
                coords=np.stack([p["side0"]+(.5-pos[:,2])*p["side_length"],p["side_center"]-pos[:,1]*p["side_length"]],1)
            else:
                coords=np.stack([p["top0"]+(.5-pos[:,2])*p["top_length"],p["top_center"]+pos[:,0]*p["top_length"]],1)
            for tr in tri:dr.polygon([tuple(q) for q in coords[tr]],fill=1)
        pred=np.asarray(im);obs=labels==component
        out[panel]=float(np.sum(pred&obs)/np.sum(pred|obs))
    if out["side"]<.90 or out["top"]<.85:raise ValueError("walrus source outline fit insufficient")
    return out

def tusk(p,name,lod,inside,pr):
    # Source front and side show two tapering curved tusks. A closed elliptical
    # cross-section and hidden root depth are inferred; no spiral or extra tusk.
    t=p["tusks"];d=t[name];n,m=(48,20) if lod=="pc" else (28,12)
    f0=np.linspace(0,1,len(d["side_x"]))
    interp=lambda key,f:float(PchipInterpolator(f0,d[key])(f))
    yfront=PchipInterpolator(f0,t["front_y"])
    pos=[];uv=[];tris=[];jo=[];we=[]
    for i,f in enumerate(np.linspace(0,1,n)):
        sx=interp("side_x",f);sy=interp("side_y",f);fx=interp("front_x",f);fy=float(yfront(f))
        rx=interp("front_halfwidth",f)*t["front_scale"];rz=interp("side_halfwidth",f)/p["side_length"]
        x0=(fx-t["front_center"])*t["front_scale"]
        y0=(p["side_center"]-sy)/p["side_length"];z0=.5-(sx-p["side0"])/p["side_length"]
        for k in range(m):
            a=2*math.pi*k/m
            pos.append([x0+rx*math.cos(a),y0,z0+rz*math.sin(a)])
            uv.append([(fx+interp("front_halfwidth",f)*.80*math.cos(a))/1253,fy/1253])
            jo.append([1,0,0,0]);we.append([1.,0,0,0])
    for i in range(n-1):
        for k in range(m):
            a=i*m+k;b=i*m+(k+1)%m;c=a+m;d2=b+m
            tris.extend(((a,c,b),(b,c,d2)))
    for i in (0,n-1):
        ring=list(range(i*m,(i+1)*m));ci=len(pos)
        pos.append(np.mean([pos[k] for k in ring],axis=0));uv.append(np.mean([uv[k] for k in ring],axis=0));jo.append([1,0,0,0]);we.append([1.,0,0,0])
        for a,b in zip(ring,ring[1:]+ring[:1]):tris.append((ci,a,b) if i==0 else (ci,b,a))
    P,T,N,metrics=core.closed_metrics(pos,tris,"walrus "+name+" tusk")
    metrics["root_intersection_vertices"]=int(sum(inside(q,pr) for q in P))
    metrics["source_tusk_length_normalized"]=float((max(d["side_y"])-min(d["side_y"]))/p["side_length"])
    metrics["rigid_head_binding"]=True
    if metrics["root_intersection_vertices"]<3:raise ValueError("walrus "+name+" tusk detached")
    return P,T,N,np.asarray(uv),np.asarray(jo),np.asarray(we),metrics

class WalrusGLB(core.GLB):
    def save(self,path):
        self.j["asset"]["generator"]="Sea Ledger source-bound odobenid profile"
        self.j["meshes"][0]["name"]="Walrus trunk, four webbed flippers and paired tusks"
        # Matte skin, distinct from reflective cetacean surface; retain original texture.
        for m in self.j["materials"]:m["pbrMetallicRoughness"]["roughnessFactor"]=.78
        super().save(path)

def produce(ref,out,lod,profile):
    base.load_deps();d=json.loads(Path(profile).read_text());p=d["profile"];im=Image.open(ref)
    if d["schema"]!="sea-ledger-odobenid-source-profile-v1" or p["key"]!="zoo_walrus" or sha(ref)!=p["source_sha256"] or Path(ref).stat().st_size!=p["source_bytes"] or im.mode!="RGB" or im.size!=(1254,1254):
        raise ValueError("walrus exact source identity mismatch")
    rgb=np.asarray(im);pr,bounds,counts,bg,labels,ids=source_edges(rgb,p)
    def params(u,pr):return base.params(u,pr,p)
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=p["umax"]:return False
        yc,yr,xr=params(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
    bones=[("root",None,[0,0,0])]
    for i,f in enumerate(core.AXIAL):bones.append((("head","body","spine_1","spine_2","pelvis","hind_base","hind_tip")[i],i,[0,0,.5-f]))
    bones += [(n,pa,[sgn*b["root_span"],b["root_y"],.5-b["root_u"]]) for n,b,pa,sgn in [('fore_l',p['fore'],2,-1),('fore_r',p['fore'],2,1),('hind_l',p['hind'],6,-1),('hind_r',p['hind'],6,1)]]
    body=core.body(pr,lod,params,p["umax"]);fins=[]
    for i,(name,b,sign) in enumerate([('fore_l',p['fore'],-1),('fore_r',p['fore'],1),('hind_l',p['hind'],-1),('hind_r',p['hind'],1)]):
        def project(q):
            u=(q[0]-p['top0'])/p['top_length'];span=abs(q[1]-p['top_center'])/p['top_length']
            f=float(np.clip((span-b['root_span'])/(b['tip_span']-b['root_span']),0,1))
            return np.array([sign*max(0.,span-b['inset']*(1-f)),b['root_y']+(b['tip_y']-b['root_y'])*f,.5-u])
        fins.append((name,core.fin(name,b['left'] if sign<0 else b['right'],project,(0,1,0),b['thickness'],8+i,pr,lod,inside,core.axial_skin,(b['root_span'],.05))))
    for name in ("left","right"):fins.append((name+"_tusk",tusk(p,name,lod,inside,pr)))
    left,right=fins[-2][1][0],fins[-1][1][0]
    if left[:,0].max()>=right[:,0].min():raise ValueError("paired tusks cross centerline")
    fit=source_fit(p,[body]+[m for _,m in fins],labels,ids)
    out=Path(out);out.mkdir(parents=True,exist_ok=False);tex,ft=base.bake(rgb,pr,p,bg,out)
    old_motion,old_glb=core.motion,core.GLB;core.motion=pinniped.motion;core.GLB=WalrusGLB
    try:glb,met=core.export_candidate(out,tex,ft,{"key":p["key"]},bones,body,fins,"walrus",pinniped.CLIPS)
    finally:core.motion,core.GLB=old_motion,old_glb
    rec={"schema":"sea-ledger-walrus-family-producer-v1","species":"walrus","asset_key":p["key"],"lod":lod,"source_sha256":sha(ref),"source_git_blob":p["source_git_blob"],"profile_sha256":sha(profile),"panel_bounds":bounds,"visible_edge_samples":counts,"source_silhouette_iou":fit,"geometry":met,"triangles":sum(v["triangles"] for v in met.values()),"bone_count":len(bones),"clips":list(pinniped.CLIPS),"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"texture_sha256":{"body":sha(tex),"fins":sha(ft)},"paired_fore_flippers":2,"paired_hind_flippers":2,"paired_tusks":2,"minimum_tusk_separation_normalized":float(right[:,0].min()-left[:,0].max()),"external_dorsal_fin":False,"source_limitations":p["description"],"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec

if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profile",type=Path,required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.lod,q.profile)))

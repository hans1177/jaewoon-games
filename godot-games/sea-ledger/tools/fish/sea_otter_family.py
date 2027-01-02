#!/usr/bin/env python3
"""Distinct source-specific sea otter with elongated tail and paired webbed feet.
No source alias, no active placement or inferred scientific species claim."""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import label
import cetacean_generator as core
import baleen_family as base

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def source_edges(rgb,p):
    # Exact connected silhouettes separate the side, dorsal and frontal panels.
    bg=np.median(rgb[:8,:8].reshape(-1,3),0)
    lab,num=label(np.max(abs(rgb.astype(float)-bg),2)>25)
    components=[]
    for k in range(1,num+1):
        yy,xx=np.where(lab==k)
        if len(xx)>1000:components.append((int(yy.min()),len(xx),[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())],k))
    components.sort()
    if [a[2] for a in components]!=p["bounds"] or [a[1] for a in components]!=p["component_pixels"]:
        raise ValueError("sea otter exact component silhouette mismatch")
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
        if len(xx)<100:raise ValueError("sea otter visible body contour unavailable")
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
    if out["side"]<.86 or out["top"]<.88:raise ValueError("sea otter source outline fit insufficient")
    return out

CLIPS={
 "Idle":(3.,1,.035,True,0.,0.),"Idle_Look":(2.8,1,.08,True,0.,0.),
 "Swim_Slow":(1.7,1,.26,True,0.,0.),"Swim_Fast":(.92,2,.40,True,0.,0.),
 "Swim_Start":(1.7,1,.26,False,0.,0.),"Swim_Stop":(1.7,1,.26,False,0.,0.),
 "Turn_L":(1.7,1,.22,False,0.,0.),"Turn_R":(1.7,1,.22,False,0.,0.),
 "Feed":(2.,1,.12,True,0.,0.),"Alert":(.9,1,.15,False,0.,0.),
 "Flee_Start":(.8,1,.42,False,0.,0.),"Surface":(1.8,1,.24,False,0.,0.),"Dive":(1.8,1,.24,False,0.,0.),
 "Supine_Rest":(3.2,1,.035,True,math.pi,math.pi),"Swim_Back":(1.8,1,.23,True,math.pi,math.pi),
 "Roll_To_Back":(2.4,1,.13,False,0.,math.pi),"Roll_To_Belly":(2.4,1,.13,False,math.pi,0.)}
def motion(g,bones,clips):
    for name,(duration,cycles,amp,loop,roll0,roll1) in clips.items():
        tt=np.linspace(0,duration,int(duration*30)+1,dtype="<f4")
        ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
        for i,(bone,pa,_) in enumerate(bones):
            rotations=[]
            for time in tt:
                z=float(time/duration);smooth=z*z*(3-2*z);wave=2*math.pi*cycles*z
                env=smooth if name=="Swim_Start" else 1-smooth if name=="Swim_Stop" else 1. if loop else math.sin(math.pi*z)**2
                quiet=name=="Supine_Rest"
                phase=0. if quiet else .55
                if bone=="root":
                    rot=core.quat_axis(roll0+(roll1-roll0)*smooth,2)
                elif bone in ("hind_l","hind_r"):
                    sign=-1 if bone.endswith("_l") else 1
                    kick=amp*(.15 if quiet else .85)*math.sin(wave+phase+(0. if quiet else sign*.4))*env
                    yaw=sign*amp*(.06 if quiet else .28)*math.sin(wave+phase)*env
                    rot=core.quat_mul(core.quat_axis(kick,0),core.quat_axis(yaw,1))
                elif bone in ("fore_l","fore_r"):
                    sign=-1 if bone.endswith("_l") else 1
                    reach=amp*(.75 if name=="Feed" else .30)*math.sin(wave+phase)*env
                    rot=core.quat_mul(core.quat_axis(sign*reach,2),core.quat_axis(amp*.22*math.sin(wave+phase)*env,0))
                elif 1<=i<=7:
                    f=(i-1)/6.;turn=.22 if name=="Turn_L" else -.22 if name=="Turn_R" else 0.
                    pitch=amp*(.13+.85*f*f)*math.sin(wave-(0. if quiet else f*1.35))*env
                    yaw=(amp*(.16+.32*f)*math.sin(wave+(0. if quiet else f*.65))+turn*f)*env
                    rot=core.quat_mul(core.quat_axis(yaw,1),core.quat_axis(pitch,0))
                else:rot=core.quat_axis(0.,0)
                rotations.append(rot)
            ai=g.acc(np.asarray(rotations,dtype="<f4"),"VEC4",5126)
            an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"})
            an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
        g.j["animations"].append(an)

def bake(rgb,pr,p,bg,out):
    body,fin=base.bake(rgb,pr,p,bg,out)
    # Match directly observed frontal head color to the anterior surface.
    # Side/dorsal texture persists on the remainder; hidden depth is inferred.
    original=np.asarray(Image.open(body)).copy();h,w=original.shape[:2]
    yy,xx=np.mgrid[:h,:w];u=xx/(w-1)*p["umax"];angle=yy/(h-1)*2*math.pi
    xs=p["side0"]+u*p["side_length"];xd=p["top0"]+u*p["top_length"]
    up,dn,tl,tr=[f(xs if i<2 else xd) for i,f in enumerate(pr)]
    x=(tr-tl)*.5/p["top_length"]*np.cos(angle)
    y=(up+dn)*.5-(dn-up)*.5*np.sin(angle)
    f=p["face_projection"];a,b,c,d=f["bounds"]
    px=np.clip(np.rint(f["center_x"]+x*f["scale_x"]).astype(int),a,c)
    py=np.clip(np.rint(f["front_anchor_y"]+(y-f["side_anchor_y"])*f["scale_y"]).astype(int),b,d)
    strength=np.clip((f["fade_end"]-u)/(f["fade_end"]-f["fade_start"]),0,1);strength=strength**2*(3-2*strength)
    face=rgb[py,px]
    Image.fromarray(np.uint8(original*(1-strength[:,:,None])+face*strength[:,:,None])).save(body)
    return body,fin

class OtterGLB(core.GLB):
    def save(self,path):
        self.j["asset"]["generator"]="Sea Ledger exact-source sea otter mustelid profile"
        self.j["meshes"][0]["name"]="Sea otter trunk, elongated axial tail, four distinct webbed paws"
        for m in self.j["materials"]:m["pbrMetallicRoughness"]["roughnessFactor"]=.72
        super().save(path)

def produce(ref,out,lod,profile):
    base.load_deps();d=json.loads(Path(profile).read_text());p=d["profile"];im=Image.open(ref)
    if d["schema"]!="sea-ledger-sea-otter-source-profile-v1" or p["key"]!="pac_sea_otter" or p.get("source_asset_key")!="zoo_sea_otter" or sha(ref)!=p["source_sha256"] or Path(ref).stat().st_size!=p["source_bytes"] or im.mode!="RGB" or im.size!=(1254,1254):
        raise ValueError("sea otter exact source identity mismatch")
    rgb=np.asarray(im);pr,bounds,counts,bg,labels,ids=source_edges(rgb,p)
    def params(u,pr):return base.params(u,pr,p)
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=p["umax"]:return False
        yc,yr,xr=params(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
    bones=[("root",None,[0,0,0])]
    for i,f in enumerate(core.AXIAL):bones.append((("head","body","spine_1","spine_2","pelvis","tail_base","tail_tip")[i],i,[0,0,.5-f]))
    bones += [(n,pa,[sgn*b["root_span"],b["root_y"],.5-b["root_u"]]) for n,b,pa,sgn in [('fore_l',p['fore'],2,-1),('fore_r',p['fore'],2,1),('hind_l',p['hind'],5,-1),('hind_r',p['hind'],5,1)]]
    body=core.body(pr,lod,params,p["umax"]);limbs=[]
    for i,(name,b,sign) in enumerate([('fore_l',p['fore'],-1),('fore_r',p['fore'],1),('hind_l',p['hind'],-1),('hind_r',p['hind'],1)]):
        def project(q):
            u=(q[0]-p['top0'])/p['top_length'];span=abs(q[1]-p['top_center'])/p['top_length']
            f=float(np.clip((span-b['root_span'])/(b['tip_span']-b['root_span']),0,1))
            return np.array([sign*max(0.,span-(b['inset']+(b.get('right_root_inset_extra',0.) if sign>0 else 0.))*(1-f)),b['root_y']+(b['tip_y']-b['root_y'])*f,.5-u])
        limbs.append((name,core.fin(name,b["left"] if sign<0 else b["right"],project,(0,1,0),b["thickness"],8+i,pr,lod,inside,core.axial_skin,(b["root_span"],.045))))
    fit=source_fit(p,[body]+[m for _,m in limbs],labels,ids)
    out=Path(out);out.mkdir(parents=True,exist_ok=False);tex,ft=bake(rgb,pr,p,bg,out)
    old_motion,old_glb=core.motion,core.GLB;core.motion=motion;core.GLB=OtterGLB
    try:glb,met=core.export_candidate(out,tex,ft,{"key":p["key"]},bones,body,limbs,"sea_otter",CLIPS)
    finally:core.motion,core.GLB=old_motion,old_glb
    rec={"schema":"sea-ledger-sea-otter-family-producer-v1","species":"sea_otter","asset_key":p["key"],"lod":lod,"source_sha256":sha(ref),"source_git_blob":p["source_git_blob"],"profile_sha256":sha(profile),"panel_bounds":bounds,"visible_edge_samples":counts,"source_silhouette_iou":fit,"geometry":met,"triangles":sum(v["triangles"] for v in met.values()),"bone_count":len(bones),"clips":list(CLIPS),"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"texture_sha256":{"body":sha(tex),"fins":sha(ft)},"paired_fore_paws":2,"paired_hind_webbed_feet":2,"elongated_axial_tail":True,"front_head_source_projection":True,"hind_foot_proportions_scientifically_verified":False,"source_limitations":p["description"],"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec

if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profile",type=Path,required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.lod,q.profile)))

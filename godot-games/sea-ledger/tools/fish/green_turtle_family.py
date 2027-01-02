#!/usr/bin/env python3
"""Independent green-turtle shell, retained dorsal/ventral artwork and four flipper rig."""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
import cetacean_generator as core

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
CLIPS={"Idle":(3.,1,.025,True),"Idle_Look":(2.8,1,.08,True),"Swim_Slow":(2.1,1,.36,True),"Swim_Fast":(1.1,2,.52,True),"Swim_Start":(2.1,1,.36,False),"Swim_Stop":(2.1,1,.36,False),"Turn_L":(1.8,1,.3,False),"Turn_R":(1.8,1,.3,False),"Feed":(2.,1,.1,True),"Alert":(.9,1,.15,False),"Flee_Start":(.9,1,.52,False),"Surface":(1.8,1,.2,False),"Dive":(1.8,1,.2,False)}

def rigid(u):return [1,0,0,0],[1.,0.,0.,0.]
def headskin(u):
    u=float(u);f=float(np.clip((.02-u)/.14,0.,1.));h=float(np.clip((-.11-u)/.16,0.,1.))
    return [1,2,3,0],[1-f,f*(1-h),f*h,0.]
def tailskin(u):
    f=float(np.clip((u-.95)/.06,0.,1.));return [1,8,0,0],[1-f,f,0.,0.]
def table(values):
    a=np.array(values,dtype=float)
    return a[:,0], [PchipInterpolator(a[:,0],a[:,i]) for i in range(1,4)]
def loft(name,values,lod,uv,skin,rigid_shell=False):
    us,curves=table(values);n,m=(96,36) if lod=="pc" else (54,24)
    if name!="body":n,m=(32,24) if lod=="pc" else (20,16)
    p=[];tex=[];jo=[];we=[];t=[]
    # Distinct upper/lower shell surfaces meet at the observed rim; keep a single closed mesh.
    angles=[(2*math.pi*k/m,1 if k<=m//2 else -1) for k in range(m+1)]
    if rigid_shell:
        angles=[(2*math.pi*k/m,1) for k in range(m//2+1)]+[(2*math.pi*k/m,-1) for k in range(m//2,m+1)]
    step=len(angles);edges=[(k,k+1) for k in range(step-1) if not (rigid_shell and k==m//2)]
    for u in np.linspace(us[0],us[-1],n):
        w,a,b=[max(.0001,float(f(u))) if i<2 else float(f(u)) for i,f in enumerate(curves)]
        for q,hemi in angles:
            s=math.sin(q);c=math.cos(q)
            if abs(s)<1e-12:s=0.
            if abs(c)<1e-12:c=0.
            y=((a if s>=0 else max(.0001,b))*s) if rigid_shell else b+a*s
            xyz=[w*c,y,.5-u];p.append(xyz);tex.append(uv(u,xyz,hemi if rigid_shell else s));j,v=skin(u);jo.append(j);we.append(v)
    for i in range(n-1):
        for k,l in edges:
            a=i*step+k;b=a+step;c=i*step+l;d=c+step;t.extend([[a,b,c],[c,b,d]])
    for i in (0,n-1):
        ring=[i*step+k for k in range(step-1) if not (rigid_shell and k==m//2+1)]
        center=np.mean(np.array([p[k] for k in ring]),0);u=.5-center[2]
        # Two cap centers share position with separate upper/lower UVs.
        cap={}
        for hemi in ([1,-1] if rigid_shell else [1]):
            ci=len(p);p.append(center.tolist());tex.append(uv(u,center,hemi));j,v=skin(u);jo.append(j);we.append(v);cap[hemi]=ci
        for k,l in edges:
            a,b=i*step+k,i*step+l;ci=cap[angles[k][1] if rigid_shell else 1]
            t.append([ci,a,b] if i==0 else [ci,b,a])
    pos,tri,norm,metrics=core.closed_metrics(p,t,name)
    pairs=[(0,step-1)]+([(m//2,m//2+1)] if rigid_shell else [])
    metrics["uv_seam_skin_mismatch"]=sum(jo[i*step+a]!=jo[i*step+b] or we[i*step+a]!=we[i*step+b] for i in range(n) for a,b in pairs)
    return pos,tri,norm,np.array(tex),np.array(jo),np.array(we),metrics

def motion(g,bones,clips):
    for name,(dur,cyc,amp,loop) in clips.items():
        tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
        for idx,(bone,pa,_) in enumerate(bones):
            arr=[]
            for t in tt:
                z=float(t/dur);sm=z*z*(3-2*z);env=sm if name=="Swim_Start" else 1-sm if name=="Swim_Stop" else 1. if loop else math.sin(math.pi*z)**2
                w=2*math.pi*cyc*z;turn=.18 if name=="Turn_L" else -.18 if name=="Turn_R" else 0.
                sign=-1 if bone.endswith("_l") else 1
                if idx in (4,5):
                    rot=core.quat_mul(core.quat_axis(sign*amp*.98*math.sin(w)*env,2),core.quat_axis(sign*amp*.62*(1-math.cos(w))*env,1))
                elif idx in (6,7):
                    rot=core.quat_mul(core.quat_axis((turn+sign*amp*.13*math.sin(w-.4))*env,1),core.quat_axis(sign*amp*.09*math.sin(w)*env,2))
                elif idx in (2,3):
                    move=amp*(.38 if name in ("Idle_Look","Feed","Alert") else .12)
                    rot=core.quat_mul(core.quat_axis((turn*.5+move*.3*math.sin(w))*env,1),core.quat_axis(move*math.sin(w)*env,0))
                elif idx==8:rot=core.quat_axis((turn*.55+amp*.07*math.sin(w))*env,1)
                else:rot=core.quat_axis(0.,0)
                arr.append(rot)
            ai=g.acc(np.asarray(arr,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":idx+1,"path":"rotation"}})
        g.j["animations"].append(an)
class TurtleGLB(core.GLB):
    def save(self,path):
        self.j["asset"]["generator"]="Sea Ledger rigid shell green turtle source reconstruction"
        self.j["meshes"][0]["name"]="rigid shell with carapace/plastron, distinct neck/head, tail and four flippers"
        self.j["materials"][0]["name"]="Source carapace and ventral plastron"
        self.j["materials"][1]["name"]="Source scale and flipper projections"
        super().save(path)
def produce(ref,vent,out,lod,profile):
    p=json.loads(Path(profile).read_text());im=Image.open(ref);vi=Image.open(vent)
    if sha(ref)!=p['source_sha256'] or Path(ref).stat().st_size!=p['source_bytes'] or sha(vent)!=p['ventral_sha256'] or Path(vent).stat().st_size!=p['ventral_bytes'] or im.mode!='RGB' or vi.mode!='RGB' or im.size!=(1254,1254) or vi.size!=(1254,1254):raise ValueError("exact green turtle source changed")
    rgb=np.array(im);vrgb=np.array(vi)
    def bounds(a,views):
        bg=np.median(a[:32,:32].reshape(-1,3),0);out=[]
        for y0,y1 in views:
            mask=np.max(abs(a[y0:y1].astype(float)-bg),2)>25;yy,xx=np.nonzero(mask);out.append([int(xx.min()),int(yy.min()+y0),int(xx.max()+1),int(yy.max()+y0+1)])
        return out
    if bounds(rgb,p["views"])!=p["bounds"] or bounds(vrgb,[[0,1254]])!=p["ventral_bounds"]:raise ValueError("source foreground bounds changed")
    def shelluv(u,xyz,s):
        # Two source projections occupy separate halves of a single atlas.
        # The shared shell rim is the only inferred transition.
        px=p["top0"]+u*p["top_length"] if s>=0 else p["ventral0"]+u*p["ventral_length"]
        py=p["top_center"]+xyz[0]*p["top_length"] if s>=0 else p["ventral_center"]+xyz[0]*p["ventral_length"]*p["ventral_span_scale"]
        return [float(np.clip(px/1253,0,1)*.5+(.5 if s<0 else 0)),float(np.clip(py/1253,0,1))]
    def sideuv(u,xyz,s):return [(p["side0"]+u*(p["side_head_length"] if u<0 else p["side_length"]))/1253,(p["side_rim"]-xyz[1]*p["side_length"])/1253]
    def topuv(u,xyz,s):return [(p["top0"]+u*p["top_length"])/1253,(p["top_center"]+xyz[0]*p["top_length"])/1253]
    shell=loft("body",p["shell"],lod,shelluv,rigid,True);head=loft("neck_head",p["head"],lod,sideuv,headskin);tail=loft("tail",p["tail"],lod,topuv,tailskin)
    _,sc=table(p["shell"])
    def inside(q,pr):
        u=.5-q[2]
        if not 0<=u<=1:return False
        w,a,b=[max(.0001,float(f(u))) for f in sc];return (q[0]/w)**2+(q[1]/(a if q[1]>=0 else b))**2<1.001
    bs=[("root",None,[0,0,0]),("shell",0,[0,0,0]),("neck",1,[0,.01,.56]),("head",2,[0,.095,.76])]
    fins=[]
    for name,d,sign,idx in [('fore_l',p['fore'],-1,4),('fore_r',p['fore'],1,5),('hind_l',p['hind'],-1,6),('hind_r',p['hind'],1,7)]:
        bs.append((name,1,[sign*d['root_span'],d['root_y'],.5-d['root_u']]))
        def project(q):
            u=(q[0]-p["top0"])/p["top_length"];span=abs(q[1]-p["top_center"])/p["top_length"];f=float(np.clip((span-d["root_span"])/(d["tip_span"]-d["root_span"]),0,1))
            return np.array([sign*max(0,span-d["inset"]*(1-f)),d["root_y"]+(d["tip_y"]-d["root_y"])*f,.5-u])
        mesh=core.fin(name,d['left'] if sign<0 else d['right'],project,(0,1,0),d["thickness"],idx,None,lod,inside,rigid)
        # Smooth shoulder/hip skin weights outside the seated root; keep shell rigid.
        for i,q in enumerate(mesh[0]):
            if not inside(q,None):
                f=float(np.clip((abs(q[0])-d["root_span"]+.02)/.105,0,1));f=f*f*(3-2*f)
                mesh[4][i]=[1,idx,0,0];mesh[5][i]=[1-f,f,0,0]
        fins.append((name,mesh))
    bs.append(("tail",1,[0,-.025,-.49]))
    # Head and tail are closed separate volumes with seated roots; shell never bends.
    for name,mesh in [("neck_head",head),("tail",tail)]:
        mesh[-1]["root_intersection_vertices"]=int(sum(inside(q,None) for q in mesh[0]))
        if mesh[-1]["root_intersection_vertices"]<3:raise ValueError(name+" floating root")
    out=Path(out);out.mkdir(parents=True,exist_ok=False)
    atlas=Image.new("RGB",(2048,1024));atlas.paste(im.resize((1024,1024),Image.Resampling.LANCZOS),(0,0));atlas.paste(vi.resize((1024,1024),Image.Resampling.LANCZOS),(1024,0));tex=out/"turtle_shell.png";atlas.save(tex)
    ft=out/"turtle_scales.png";im.resize((1024,1024),Image.Resampling.LANCZOS).save(ft)
    old_motion,old_glb=core.motion,core.GLB;core.motion=motion;core.GLB=TurtleGLB
    try:glb,met=core.export_candidate(out,tex,ft,{'key':p['key']},bs,shell,[("neck_head",head),("tail",tail),*fins],"green_turtle",CLIPS)
    finally:core.motion,core.GLB=old_motion,old_glb
    rec={"schema":"sea-ledger-green-turtle-producer-v1","species":"green_turtle","asset_key":p["key"],"canonical_card":p["canonical_card"],"lod":lod,"source_sha256":sha(ref),"ventral_sha256":sha(vent),"source_git_blob":p["source_git_blob"],"profile_sha256":sha(profile),"geometry":met,"triangles":sum(x["triangles"] for x in met.values()),"bone_count":len(bs),"clips":list(CLIPS),"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"texture_sha256":{"body":sha(tex),"fins":sha(ft)},"paired_fore_flippers":2,"paired_hind_flippers":2,"shell_rigid":True,"ventral_plastron_source_projected":True,"source_limitations":p["limitations"],"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False};(out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--ventral",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profile",type=Path,required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.ventral,q.output,q.lod,q.profile)))

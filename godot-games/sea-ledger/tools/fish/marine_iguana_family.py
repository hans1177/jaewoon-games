#!/usr/bin/env python3
"""Original marine iguana: scaled longitudinal body, four articulated
sprawling limbs with observed digit rays, discrete dorsal spines, lateral
swim tail. Hidden surfaces are artistic inference; review only."""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import label
from scipy.signal import find_peaks
import cetacean_generator as core
import baleen_family as base
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
CLIPS={"Idle":(3.,1,.06,True),"Idle_Look":(2.5,1,.12,True),"Walk":(1.8,1,.30,True),"Run":(1.,2,.45,True),"Swim_Slow":(1.9,1,.30,True),"Swim_Fast":(1.05,2,.45,True),"Swim_Start":(1.9,1,.30,False),"Swim_Stop":(1.9,1,.30,False),"Turn_L":(1.8,1,.27,False),"Turn_R":(1.8,1,.27,False),"Feed":(2.,1,.10,True),"Alert":(.9,1,.18,False),"Flee_Start":(.9,1,.42,False),"Surface":(1.8,1,.20,False),"Dive":(1.8,1,.20,False)}
def motion(g,bones,clips):
 for name,(dur,cyc,amp,loop) in clips.items():
  tt=np.linspace(0,dur,int(dur*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
  for i,(bone,pa,_) in enumerate(bones):
   rot=[]
   for t in tt:
    z=float(t/dur);sm=z*z*(3-2*z);env=sm if name=="Swim_Start" else 1-sm if name=="Swim_Stop" else 1. if loop else math.sin(math.pi*z)**2
    w=2*math.pi*cyc*z
    turn=.14 if name=="Turn_L" else -.14 if name=="Turn_R" else 0.
    if bone=="root":
     pitch=(.10 if name=="Surface" else -.14 if name=="Dive" else 0.)*env
     q=core.quat_axis(pitch,0)
    elif bone in ("head","body","spine_1","pelvis","tail_base","tail_mid","tail_tip"):
     f=(i-1)/6.;swim=name.startswith("Swim") or name in ("Turn_L","Turn_R","Surface","Dive")
     yaw=(amp*(.10+.80*f*f) if swim else amp*(.08+.18*f))*math.sin(w-f*1.8)*env+turn*f*env
     pitch=amp*.12*math.sin(w-f*.8)*env if name in ("Feed","Alert","Idle_Look","Walk","Run") else 0.
     q=core.quat_mul(core.quat_axis(yaw,1),core.quat_axis(pitch,0))
    else:
     # Opposite diagonal limbs alternate on land; swim tucks limbs while
     # lateral axial tail supplies the major motion. Digits retain own bones.
     sign=-1 if "_l_" in bone else 1;front=bone.startswith("fore")
     phase=w+(0 if front==(sign<0) else math.pi);swim=name.startswith("Swim") or name in ("Turn_L","Turn_R","Surface","Dive")
     stride=amp*math.sin(phase)*env if name in ("Walk","Run","Flee_Start") else .06*amp*math.sin(phase)*env
     tuck=(.13 if swim else 0.)*env
     if bone.endswith("_upper"):q=core.quat_mul(core.quat_axis(sign*(stride*.60+tuck),1),core.quat_axis(sign*stride*.35,2))
     elif bone.endswith("_lower"):q=core.quat_axis(-sign*stride*.72,2)
     elif bone.endswith("_foot"):q=core.quat_axis(sign*stride*.26,1)
     else:q=core.quat_axis(sign*stride*.13,0)
    rot.append(q)
   idx=g.acc(np.asarray(rot,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":idx,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
  g.j["animations"].append(an)
class IguanaGLB(core.GLB):
 def save(self,path):
  self.j["asset"]["generator"]="Sea Ledger exact source marine iguana specialist"
  self.j["meshes"][0]["name"]="Scaled iguana trunk, articulated sprawling legs, digits and dorsal spine crest"
  for m in self.j["materials"]:m["pbrMetallicRoughness"]["roughnessFactor"]=.84
  self.j["materials"][0]["name"]="Source observed reptile side and dorsal scales";self.j["materials"][1]["name"]="Source dorsal claws and side crest projections"
  super().save(path)
def mesh_tube(name,points,radii,lod,skin,uv_fn):
 points=np.asarray(points,float);r=np.asarray(radii,float);K=12 if lod=="pc" else 8
 rings=[];uv=[];joint=[];weights=[];tris=[]
 for i,(point,rad) in enumerate(zip(points,r)):
  d=points[min(i+1,len(points)-1)]-points[max(0,i-1)];d/=np.linalg.norm(d);a=np.cross(d,[0.,1.,0.] if abs(d[1])<.85 else [1.,0.,0.]);a/=np.linalg.norm(a);b=np.cross(d,a)
  for t in np.arange(K)*2*np.pi/K:
   q=point+rad*(np.cos(t)*a+np.sin(t)*b);rings.append(q);uv.append(uv_fn(q));j,w=skin(q);joint.append(j);weights.append(w)
 for i in range(len(points)-1):
  for k in range(K):
   a=i*K+k;b=i*K+(k+1)%K;c=a+K;d=b+K;tris.extend([[a,c,b],[b,c,d]])
 for i in (0,len(points)-1):
  center=points[i];ci=len(rings);rings.append(center);uv.append(uv_fn(center));j,w=skin(center);joint.append(j);weights.append(w)
  for k in range(K):
   a=i*K+k;b=i*K+(k+1)%K;tris.append([ci,a,b] if i==0 else [ci,b,a])
 pos,tri,norm,met=core.closed_metrics(rings,tris,name)
 return pos,tri,norm,np.array(uv),np.array(joint),np.array(weights),met
def source_fit(p,meshes,lab,ids):
 out={}
 for view,idx in zip(("side","top"),ids[:2]):
  q=Image.new("1",(1254,1254));d=ImageDraw.Draw(q)
  for mesh in meshes:
   pos,tri=mesh[:2]
   if view=="side":xy=np.c_[p["side0"]+(.5-pos[:,2])*p["side_length"],p["side_center"]-pos[:,1]*p["side_length"]]
   else:xy=np.c_[p["top0"]+(.5-pos[:,2])*p["top_length"],p["top_center"]+pos[:,0]*p["top_length"]]
   for t in tri:d.polygon([tuple(a) for a in xy[t]],fill=1)
  a=np.asarray(q);b=lab==idx;out[view]=float((a&b).sum()/(a|b).sum())
 return out
def produce(ref,out,lod,profile):
 base.load_deps();d=json.loads(Path(profile).read_text());p=d["profile"];im=Image.open(ref)
 if d["schema"]!="sea-ledger-marine-iguana-profile-v1" or sha(ref)!=p["source_sha256"] or Path(ref).stat().st_size!=p["source_bytes"] or im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("exact iguana source changed")
 rgb=np.asarray(im);bg=np.median(rgb[:8,:8].reshape(-1,3),0);lab,n=label(np.max(abs(rgb.astype(float)-bg),2)>25);cs=[]
 for i in range(1,n+1):
  y,x=np.where(lab==i)
  if len(x)>1000:cs.append(([int(x.min()),int(y.min()),int(x.max()),int(y.max())],int(len(x)),i))
 cs.sort(key=lambda x:x[0][1])
 if [c[0] for c in cs]!=p["bounds"] or [c[1] for c in cs]!=p["component_pixels"]:raise ValueError("exact source component bounds changed")
 rows=np.asarray(p["outline_stations"],float);pr=[PchipInterpolator(rows[:,0] if i<2 else rows[:,3],rows[:,[1,2,4,5][i]]) for i in range(4)]
 def params(u,pr):return base.params(u,pr,p)
 def inside(q):
  u=.5-q[2]
  if not 0<=u<=1:return False
  yc,yr,xr=params(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<1.01
 def top_world(q):
  x,y,side_y=q;return np.array([(y-p["top_center"])/p["top_length"],(p["side_center"]-side_y)/p["side_length"],.5-(x-p["top0"])/p["top_length"]])
 def topuv(q):return [(p["top0"]+(.5-q[2])*p["top_length"])/1253.,(p["top_center"]+q[0]*p["top_length"])/1253.]
 def sideuv(q):return [(p["side0"]+(.5-q[2])*p["side_length"])/1253.,(p["side_center"]-q[1]*p["side_length"])/1253.]
 def rigid(i):return lambda q:([i,0,0,0],[1.,0.,0.,0.])
 def axial(q):return core.axial_skin(float(.5-q[2]))
 bones=[("root",None,[0,0,0])]+[(name,i,[0,0,.5-f]) for i,(name,f) in enumerate(zip(("head","body","spine_1","pelvis","tail_base","tail_mid","tail_tip"),core.AXIAL))]
 body=core.body(pr,lod,params,1.)
 meshes=[];root_contacts={}
 for name,l in p["limbs"].items():
  pts=[top_world(x) for x in l["path"]];sizes=np.array(l["radii_px"])/p["side_length"]
  parent=2 if name.startswith("fore") else 4
  idx=[]
  for seg,suffix in enumerate(("upper","lower","foot")):
   i=len(bones);bones.append((name+"_"+suffix,parent,pts[seg].tolist()));idx.append(i);parent=i
   a,b=pts[seg],pts[seg+1];direction=(b-a)/np.linalg.norm(b-a);r0,r1=sizes[seg:seg+2]
   rootskin=lambda q,i=i:axial(q) if inside(q) else rigid(i)(q)
   m=mesh_tube(name+"_"+suffix,[a-direction*r0*.22,a+(b-a)*.35,b+direction*r1*.18],[r0*.78,r0,r1],lod,rootskin if seg==0 else rigid(i),topuv)
   if seg==0:
    c=sum(inside(q) for q in m[0]);root_contacts[name]=int(c)
    if c<3:raise ValueError(name+" detached limb root")
   meshes.append((name+"_"+suffix,m))
  for k,toe in enumerate(l["digits"]):
   a=top_world(toe[:3]);b=top_world(toe[3:6]);i=len(bones);bones.append((name+"_digit"+str(k+1),idx[-1],a.tolist()));rad=toe[6]/p["side_length"];d=b-a;direction=d/np.linalg.norm(d)
   m=mesh_tube(name+"_digit"+str(k+1),[a-direction*rad*.2,a+d*.55+np.array([0,rad*.25,0]),b],[rad,rad*.65,max(.00055,rad*.22)],lod,rigid(i),topuv)
   meshes.append((name+"_digit"+str(k+1),m))
 # Extract distinct visible crest peaks from exact side mask; body baseline is
 # independently traced without spines. Keep source-inferred thin tapered base.
 x=np.arange(145,1232);upper=np.array([np.where(lab[:,q]==cs[0][2])[0].min() for q in x]);base_y=pr[0](x)
 peaks,_=find_peaks(base_y-upper,distance=9,prominence=4)
 for j in peaks:
  tipx=float(x[j]);tipy=float(upper[j]);height=float(base_y[j]-tipy)
  if height<5:continue
  rootx=tipx-min(10,height*.28);u=(rootx-p["side0"])/p["side_length"];yc,yr,xr=params(u,pr);root=np.array([0.,yc+yr-.0015,.5-u]);tip=np.array([0.,(p["side_center"]-tipy)/p["side_length"],.5-(tipx-p["side0"])/p["side_length"]])
  rad=min(4.5,max(1.9,height*.13))/p["side_length"]
  m=mesh_tube("crest_"+str(j),[root,root+(tip-root)*.62,tip],[rad,rad*.57,max(.00045,rad*.15)],lod,axial,sideuv)
  if not any(inside(q) for q in m[0]):raise ValueError("crest root detached")
  meshes.append(("crest_"+str(j),m))
 fit=source_fit(p,[body]+[m for _,m in meshes],lab,[c[2] for c in cs])
 if fit["side"]<.82 or fit["top"]<.82:raise ValueError("source silhouette fit insufficient "+str(fit))
 out.mkdir(parents=True,exist_ok=False);tex,fintex=base.bake(rgb,pr,p,bg,out)
 old_motion,old_glb=core.motion,core.GLB;core.motion=motion;core.GLB=IguanaGLB
 try:glb,metrics=core.export_candidate(out,tex,fintex,{"key":p["key"]},bones,body,meshes,"marine_iguana",CLIPS)
 finally:core.motion,core.GLB=old_motion,old_glb
 rec={"schema":"sea-ledger-marine-iguana-producer-v1","species":"marine_iguana","asset_key":p["key"],"source_sha256":sha(ref),"profile_sha256":sha(profile),"lod":lod,"source_silhouette_iou":fit,"body_root_intersection_vertices":root_contacts,"distinct_crest_spines":sum(n.startswith("crest_") for n,_ in meshes),"digit_rays":20,"geometry":metrics,"triangles":sum(x["triangles"] for x in metrics.values()),"bone_count":len(bones),"clips":list(CLIPS),"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"scientific_anatomy_verified":False,"source_limitations":"Source-specific two-plane body and observed limb/toe/spine silhouettes; hidden lateral cross-section, occluded toes and gait contact inferred, not biological scan."}
 (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profile",type=Path,required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.output,x.lod,x.profile)))

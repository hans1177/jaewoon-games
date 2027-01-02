#!/usr/bin/env python3
"""Source-pinned wading-bird family: separate long neck, body, long legs, wing plates.
Landmarks are observed creative-image proposals, not an anatomy/semantic approval.
No compact galliform or turkey body, no runtime deployment.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial.transform import Rotation
from birds.compact_galliform_source import closed_mesh,rings_mesh,q,qmul,qblend
from birds import galliform_turkey as rig
from fish.fish_gltf import GLB
CLIPS={"Idle":(2.,True),"Walk":(1.0,True),"Run":(.58,True),"Peck":(1.1,False),"Alert":(.8,False),"Fly_Takeoff":(1.05,False),"Fly_Flap":(.95,True),"Fly_Glide":(1.2,True),"Fly_Land":(1.05,False),"Flee_Start":(1.05,False)}
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def unit(v):
 n=np.linalg.norm(v)
 if n<1e-8:raise ValueError("zero segment")
 return np.asarray(v)/n
def read_profiles(path):
 d=json.loads(Path(path).read_text())
 if d.get("schema")!="sea-ledger-wading-family-profiles-v1":raise ValueError("invalid wading profiles")
 return d["profiles"]
class Wader:
 def __init__(self,ref,p,species,lod):
  self.p=p;self.species=species;self.lod=lod;self.mobile=lod=="mobile";self.ref=ref
  if p.get("status")!="ATTEMPT_HOLD":raise ValueError(p.get("status","profile unavailable"))
  if sha(ref)!=p["source_sha256"]:raise ValueError("exact source changed")
  im=Image.open(ref)
  if im.mode!="RGB" or im.format!="PNG":raise ValueError("original opaque RGB PNG required")
  self.im=im;self.w,self.h=im.size;self.ss=p["standing_height_m"]/(p["ground_y"]-p["head_top_y"]);self.fs=p["standing_height_m"]/p["front_height_px"]
  self.rest={};self.parent={};self.parts=[];self.fold={};self.wing_scale={};self.gait={};self.gait_attempts={}
  B=p["body"];self.joint("root",None,[0,0,0]);self.joint("pelvis","root",self.side(B["center"]));self.joint("chest","pelvis",self.side([B["center"][0]-B["half_length"]*.4,B["center"][1]-B["half_height"]*.15]))
  for i,pt in enumerate(p["neck"]):self.joint("neck_"+str(i),"chest" if i==0 else "neck_"+str(i-1),self.side(pt[:2]))
  self.joint("head","neck_"+str(len(p["neck"])-1),self.rest["neck_"+str(len(p["neck"])-1)])
  self.joint("beak","head",self.side(p["beak"][0][:2]));self.joint("tail","pelvis",self.side([B["center"][0]+B["half_length"]*.75,B["center"][1]+B["half_height"]*.35]))
  for lab,s in (("L",1),("R",-1)):
   x=s*p["front_foot_span_px"]*self.fs*.5
   for i,n in enumerate(("hip","knee","hock","foot")):self.joint(n+"_"+lab,"pelvis" if i==0 else ("hip","knee","hock")[i-1]+"_"+lab,self.side(p["leg"][i],x))
   foot=self.rest["foot_"+lab]
   for i,dx in enumerate((-.50,0,.50,-.25)):
    z=p["toe_length_px"]*self.ss*(.85 if i in (0,2) else 1 if i==1 else -.30)
    end=np.array([foot[0]+s*dx*p["toe_span_px"]*self.ss,.003,z+foot[2]])
    self.joint("toe"+str(i)+"_"+lab,"foot_"+lab,foot+(end-foot)*.14)
    self.joint("toe"+str(i)+"_tip_"+lab,"toe"+str(i)+"_"+lab,end)
 def joint(self,n,pa,pos):
  if n in self.rest or pa is not None and pa not in self.rest:raise ValueError("bad joint hierarchy")
  self.rest[n]=np.asarray(pos,float);self.parent[n]=pa
 def side(self,xy,x=0):return np.array([x,(self.p["ground_y"]-xy[1])*self.ss,(self.p["side_origin_x"]-xy[0])*self.ss])
 def uv_side(self,v):return np.clip(np.c_[(self.p["side_origin_x"]-v[:,2]/self.ss)/(self.w-1),(self.p["ground_y"]-v[:,1]/self.ss)/(self.h-1)],0,1)
 def uv(self,xy):return np.clip(np.asarray(xy)/[self.w-1,self.h-1],0,1)
 def indices(self,names,weights):
  idx=list(self.rest);a=np.zeros((len(weights),4),np.uint8);b=np.zeros((len(weights),4),np.float32)
  for i,(nn,ww) in enumerate(zip(names,weights)):
   for j,(n,w) in enumerate(zip(nn,ww)):a[i,j]=idx.index(n);b[i,j]=w
  return a,b
 def part(self,name,p,t,n,weights,uv=None):
  p,t,n=closed_mesh(p,t)
  if uv is None:uv=self.uv_side(p)
  self.parts.append((name,p,t,n,weights,np.asarray(uv,float)))
 def rigid(self,bone,count):return self.indices([[bone]]*count,[[1.]]*count)
 def path(self,name,points,radii,bones,segments=None):
  points=np.asarray(points,float);radii=np.asarray(radii,float);K=segments or (10 if self.mobile else 16)
  if len(points)!=len(radii) or len(points)!=len(bones) or np.min(radii)<=0:raise ValueError("invalid measured path")
  rings=[]
  for i,(x,r) in enumerate(zip(points,radii)):
   prev=points[max(0,i-1)];nxt=points[min(len(points)-1,i+1)];d=unit(nxt-prev)
   u=unit(np.cross(d,[1.,0,0] if abs(d[0])<.9 else [0.,1,0]));v=unit(np.cross(d,u));ang=np.arange(K)*2*np.pi/K
   rings.append(x+r*(np.cos(ang)[:,None]*u+np.sin(ang)[:,None]*v))
  p,t,n=rings_mesh(rings);names=[];weights=[]
  for i,b in enumerate(bones):
   prev=bones[max(0,i-1)];nxt=bones[min(len(bones)-1,i+1)]
   values=([prev,b,nxt],[.12,.76,.12])
   for j in range(K):names.append(values[0]);weights.append(values[1])
  names.extend([[bones[0]],[bones[-1]]]);weights.extend([[1],[1]])
  self.part(name,p,t,n,self.indices(names,weights))
 def body(self):
  B=self.p["body"];center=self.side(B["center"]);R=np.array([B["half_width"],B["half_height"],B["half_length"]])*self.ss
  # Separate longitudinal torso with tapered shoulders/tail; no cross-section spanning a neck/body gap.
  L=20 if self.mobile else 36;K=20 if self.mobile else 32;rings=[]
  for t in np.linspace(-.997,.997,L):
   ang=np.arange(K)*2*np.pi/K;scale=math.sqrt(1-t*t)
   rings.append(center+np.c_[R[0]*scale*np.cos(ang),R[1]*scale*np.sin(ang)-.12*R[1]*t,np.full(K,R[2]*t)])
  p,t,n=rings_mesh(rings);w=np.clip((p[:,2]-center[2])/(R[2]*2)+.5,0,1)
  self.part("separate measured torso",p,t,n,self.indices([["pelvis","chest"]]*len(p),np.c_[1-w,w]))
  points=[self.rest["neck_"+str(i)] for i in range(len(self.p["neck"]))]
  self.path("continuous curved articulated neck",points,[x[2]*self.ss for x in self.p["neck"]],["neck_"+str(i) for i in range(len(points))])
  # Head distinct oval behind bill, source sampling from exact side.
  c=self.rest["head"];r=self.p["neck"][-1][2]*self.ss
  hp=[c+np.array([0,0,-r*.65]),c,c+np.array([0,0,r*.65])]
  self.path("head",hp,[r*.55,r*1.03,r*.60],["head"]*3)
  self.path("source-shaped bill",[self.side(x[:2]) for x in self.p["beak"]],[x[2]*self.ss for x in self.p["beak"]],["beak"]*len(self.p["beak"]))
  self.path("short measured tail",[self.rest["tail"],self.side(B["tail"])],[R[0]*.51,R[0]*.14],["tail"]*2)
 def legs(self):
  for lab in ("L","R"):
   names=[x+"_"+lab for x in ("hip","knee","hock","foot")]
   self.path("source long leg "+lab,[self.rest[x] for x in names],[x*self.ss for x in self.p["leg_radii_px"]],names)
   # Separate anatomical digit sockets inside a metatarsal pad. The previous
   # coincident shared foot-center cap generated four globally welded edges.
   # Each toe now starts at its actual distinct socket (no epsilon jitter).
   foot=self.rest["foot_"+lab];sockets=[self.rest["toe"+str(i)+"_"+lab] for i in range(4)]
   pad=np.mean(sockets[:3],axis=0)
   self.path("metatarsal digit pad "+lab,[foot,pad],[.006,.009],["foot_"+lab]*2,segments=10)
   for i in range(4):
    b="toe"+str(i)+"_"+lab;end="toe"+str(i)+"_tip_"+lab
    socket=self.rest[b];tip=self.rest[end];middle=socket+.48*(tip-socket)
    self.path("articulated toe "+b,[socket,middle,tip],[.004,.0032,.0015],[b,b,end],segments=8)
   if self.p["webbed"]:
    foot=self.rest["foot_"+lab];tips=[self.rest["toe"+str(i)+"_tip_"+lab] for i in range(3)]
    self.web_plate("webbed front digits "+lab,np.array([foot,*tips]),"foot_"+lab)
 def web_plate(self,name,outline,bone):
  p=np.vstack((outline+[0,.001,0],outline-[0,.001,0]));K=len(outline)
  t=[]
  for i in range(1,K-1):t.extend([(0,i,i+1),(K,K+i+1,K+i)])
  for i in range(K):
   j=(i+1)%K;t.extend([(i,j,K+j),(i,K+j,K+i)])
  self.part(name,p,np.asarray(t),None,self.rigid(bone,len(p)))
 def wings(self):
  W=self.p["wing"];a=np.asarray(W["center"],float);ds=1/W["dorsal_px_per_m"]
  for lab,sign,key in (("L",-1,"left"),("R",1,"right")):
   outline=np.asarray(W[key],float);span=np.max(abs(outline[:,0]-a[0]));chord=np.ptp(outline[:,1])
   if span<50 or chord<20:raise ValueError("unmeasured wing")
   root=self.side(W["root"],sign*self.p["body"]["half_width"]*.83*self.ss)
   F=np.array([[0,-sign,0],[0,0,1],[-sign,0,0]],float)
   sr=min(1.,W["folded_length_px"]*self.ss/(span*ds));cr=min(1.,W["folded_depth_px"]*self.ss/(chord*ds))
   if min(sr,cr)<.15:raise ValueError("fold ratio outside review envelope")
   def world(xy,h):return root+F@np.array([(xy[0]-a[0])*ds*sr,h,(a[1]-xy[1])*ds*cr])
   bones=[]
   for i,f in enumerate((0,.4,.72,1.)):
    b="wing_"+("shoulder","elbow","wrist","tip")[i]+"_"+lab;self.joint(b,"chest" if i==0 else bones[-1],world(a+[sign*span*f,0],0));bones.append(b)
   self.fold[lab]=tuple(Rotation.from_matrix(F.T).as_quat());self.wing_scale[lab]=np.array([1.,1/cr,1/sr])
   # Source-native boundary, two thickened surfaces. The unobserved underside is a projection, not measured.
   # Insert midpoint samples on each edge; root contour retained. Interior fan from polygon centroid.
   xy=np.asarray([v for i,p in enumerate(outline) for v in (p,(p+outline[(i+1)%len(outline)])*.5)])
   center=xy.mean(0);xy=np.vstack((center,xy));K=len(xy);pts=np.vstack(([world(p,.002 if i==0 else .001) for i,p in enumerate(xy)],[world(p,-.002 if i==0 else -.001) for i,p in enumerate(xy)]))
   tris=[]
   for i in range(1,K):
    j=1+(i%(K-1));tris.extend([(0,i,j),(K,K+j,K+i),(i,j,K+j),(i,K+j,K+i)])
   frac=np.clip(abs(xy[:,0]-a[0])/span,0,1);stations=np.array([0,.4,.72,1]);names=[];weights=[]
   for f in np.tile(frac,2):
    k=min(2,max(0,int(np.searchsorted(stations,f,side="right")-1)));v=(f-stations[k])/(stations[k+1]-stations[k]);names.append([bones[k],bones[k+1]]);weights.append([1-v,v])
   self.part("source polygon wing "+lab,pts,np.asarray(tris),None,self.indices(names,weights),self.uv(np.vstack((xy,xy))))
 def pose(self,clip,t):
  Q={n:rig.ID for n in self.rest};S=rig.smooth;P=rig.pulse
  neck=["neck_"+str(i) for i in range(len(self.p["neck"]))]
  if clip in ("Walk","Run"):
   stance=.65 if clip=="Walk" else .55;factor=self.gait.get(clip,.18)
   for lab,offset in (("L",0.),("R",.5)):
    k,h,f=[self.rest[x+"_"+lab] for x in ("knee","hock","foot")]
    l1=np.linalg.norm(h-k);l2=np.linalg.norm(f-h);phase=(t+offset)%1;stride=factor*(l1+l2);lift=.09*(l1+l2)
    if phase<stance:y=f[1];z=f[2]+stride*(.5-phase/stance)
    else:u=(phase-stance)/(1-stance);y=f[1]+lift*P(u);z=f[2]+stride*(-.5+S(u))
    target=np.array([f[0],y,z]);hk=np.asarray(rig.solve_leg(tuple(k),tuple(target),l1,l2));qk=rig.align(tuple(h-k),tuple(hk-k));qh=rig.align(tuple(f-h),tuple(target-hk))
    Q["knee_"+lab]=qk;Q["hock_"+lab]=rig.qmul(rig.qinv(qk),qh);Q["foot_"+lab]=rig.qinv(qh)
   for n in neck:Q[n]=q((1,0,0),1.5*math.sin(4*math.pi*t)/len(neck))
  elif clip=="Idle":
   Q["head"]=q((0,1,0),4*math.sin(2*math.pi*t));Q[neck[-2]]=q((1,0,0),2*math.sin(2*math.pi*t))
  elif clip in ("Peck","Alert"):
   if clip=="Peck":
    for n in neck:Q[n]=q((1,0,0),14*P(t)/len(neck))
    Q["head"]=q((1,0,0),12*P(t))
   else:Q["head"]=q((0,1,0),20*math.sin(2*math.pi*t)*P(t))
  else:
   dep=1. if clip in ("Fly_Flap","Fly_Glide") else S(t) if clip in ("Fly_Takeoff","Flee_Start") else 1-S(t)
   flap=0. if clip=="Fly_Glide" else math.sin(2*math.pi*t)*dep
   for lab,sign in (("L",-1),("R",1)):
    Q["wing_shoulder_"+lab]=qmul(q((0,0,1),sign*28*flap),qblend(rig.ID,self.fold[lab],dep))
    Q["wing_elbow_"+lab]=q((1,0,0),sign*7*flap);Q["wing_wrist_"+lab]=q((1,0,0),sign*4*flap)
    Q["hip_"+lab]=q((1,0,0),-60*dep);Q["hock_"+lab]=q((1,0,0),-8*dep)
   for n in neck:Q[n]=q((1,0,0),-9*dep/len(neck))
   Q["tail"]=q((1,0,0),-4*dep)
  return Q
 def select_gait(self):
  for clip,choices in (("Walk",(.18,.12,.08,.04,.02)),("Run",(.26,.18,.12,.08,.04,.02))):
   results=[]
   for factor in choices:
    self.gait[clip]=factor
    try:
     for t in np.linspace(0,1,121):self.pose(clip,float(t))
     ok=True
    except ValueError:ok=False
    results.append({"factor":factor,"reachable":ok})
    if ok:break
   else:raise ValueError("exact long-leg gait targets unreachable; profile requires correction")
   self.gait_attempts[clip]=results
 def write(self,out):
  # Source texture downscaled once only; geometry UV selects exact projected raw regions.
  im=self.im.copy();im.thumbnail((768,768) if self.mobile else (1536,1536),Image.Resampling.LANCZOS);im.save(out/"source_atlas.png")
  g=GLB("Sea Ledger wading source family candidate");j=g.j;tx=g.tx(out/"source_atlas.png","image/png")
  j["materials"]=[{"name":"source-projected wader plumage skin and bill","pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"roughnessFactor":.78,"metallicFactor":0}}]
  names=list(self.rest);j["nodes"]=[{"name":self.species,"children":[1]}]
  for n in names:
   pa=self.parent[n];j["nodes"].append({"name":n,"translation":(self.rest[n]-(self.rest[pa] if pa else 0)).tolist()})
  for i,n in enumerate(names):
   if self.parent[n]:j["nodes"][1+names.index(self.parent[n])].setdefault("children",[]).append(i+1)
  ib=np.tile(np.eye(4),(len(names),1,1));ib[:,3,:3]=-np.asarray([self.rest[n] for n in names])
  j["skins"]=[{"joints":list(range(1,len(names)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)}]
  prim=[];tris=0
  for label,p,t,n,(ids,w),uv in self.parts:
   if len(ids)!=len(p) or np.max(abs(w.sum(1)-1))>1e-5 or not np.all(np.isfinite(p)):raise ValueError("invalid measured skin")
   a={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"JOINTS_0":g.acc(ids,"VEC4",5121,34962),"WEIGHTS_0":g.acc(w.astype("<f4"),"VEC4",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962)}
   prim.append({"attributes":a,"indices":g.acc(t.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":0});tris+=len(t)
  if tris>(6000 if self.mobile else 16000):raise ValueError("existing avian triangle budget exceeded")
  j["meshes"]=[{"name":"long-legged source wader","primitives":prim}];j["nodes"].append({"name":"wader mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
  self.select_gait()
  for clip,(dur,loop) in CLIPS.items():
   tt=np.linspace(0,dur,max(20,int(dur*30)+1),dtype="<f4");frames=[self.pose(clip,float(t/dur)) for t in tt];ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":clip,"samplers":[],"channels":[]}
   def channel(n,path,arr,typ):
    ai=g.acc(np.asarray(arr,dtype="<f4"),typ,5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":1+names.index(n),"path":path}})
   for n in names:
    arr=np.asarray([f[n] for f in frames],np.float32)
    if not np.all(np.isfinite(arr)) or np.max(abs(np.linalg.norm(arr,axis=1)-1))>1e-5:raise ValueError("rotation validity")
    if np.max(abs(arr-np.array([0,0,0,1])))>1e-6:channel(n,"rotation",arr,"VEC4")
   if clip in ("Fly_Takeoff","Fly_Flap","Fly_Glide","Fly_Land","Flee_Start"):
    dp=[1. if clip in ("Fly_Flap","Fly_Glide") else rig.smooth(float(t/dur)) if clip in ("Fly_Takeoff","Flee_Start") else 1-rig.smooth(float(t/dur)) for t in tt]
    for lab in ("L","R"):channel("wing_shoulder_"+lab,"scale",[1+(self.wing_scale[lab]-1)*d for d in dp],"VEC3")
   if not an["channels"]:raise ValueError("empty motion")
   j["animations"].append(an)
  file=out/(self.species+("_mobile" if self.mobile else "")+".glb");g.save(file)
  return {"file":file.name,"sha256":sha(file),"bytes":file.stat().st_size,"triangles":tris,"joints":len(names),"clips":list(CLIPS),"parts":len(prim),"gait_attempts":self.gait_attempts,"neck_joints":len(self.p["neck"]),"source_projection":"UV source atlas; hidden underside/depth inferred","wing_fold_scale":{k:v.tolist() for k,v in self.wing_scale.items()}}
def produce(ref,profiles,species,out,lod):
 p=read_profiles(profiles)[species];out.mkdir(parents=True,exist_ok=False);w=Wader(ref,p,species,lod);w.body();w.legs();w.wings();r=w.write(out)
 r.update(schema="sea-ledger-wading-candidate-v1",species=species,lod=lod,source_sha256=sha(ref),profile_sha256=sha(profiles),inference=p["inference"],status="REVIEW_HOLD",visual_approval=False,native_render_verified=False,production_activation=False)
 (out/"receipt.json").write_text(json.dumps(r,indent=2)+"\n");return r
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profiles,x.species,x.output,x.lod)))

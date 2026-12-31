#!/usr/bin/env python3
"""Measured float + crest + individually articulated observed tentacle paths."""
import argparse, hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt,binary_fill_holes,binary_closing,label
import cetacean_generator as core
import baleen_family as base
from marine_iguana_family import mesh_tube

CLIPS={"Idle":(4.,1,.10,True),"Drift":(3.5,1,.18,True),"Drift_Glide":(5.,1,.08,True),"Drift_Start":(3.5,1,.18,False),"Drift_Stop":(3.5,1,.18,False),"Tentacle_Curl":(3.,1,.25,True),"Surface_Bob":(3.,1,.13,True)}
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def motion(g,bones,clips):
 for name,(dur,cyc,amp,loop) in clips.items():
  tt=np.linspace(0,dur,int(dur*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
  for i,(bone,pa,_) in enumerate(bones):
   rot=[]
   for t in tt:
    z=float(t/dur);sm=z*z*(3-2*z);env=sm if name=="Drift_Start" else 1-sm if name=="Drift_Stop" else 1.
    w=2*math.pi*cyc*z
    if bone=="root":q=core.quat_axis(amp*.22*math.sin(w)*env,2)
    elif bone=="float":q=core.quat_axis(amp*.16*math.sin(w+.2)*env,1)
    else:
     seq=(i-2)//5;seg=(i-2)%5
     q=core.quat_mul(core.quat_axis(amp*(.16+.09*seg)*math.sin(w-seg*.7+seq*.55)*env,0),core.quat_axis(amp*(.12+.07*seg)*math.sin(w-seg*.5+seq*.9)*env,2))
    rot.append(q)
   idx=g.acc(np.asarray(rot,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":idx,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
  g.j["animations"].append(an)
class FloatGLB(core.GLB):
 def save(self,path):
  self.j["asset"]["generator"]="Sea Ledger measured surface float with independent tentacle strands"
  self.j["meshes"][0]["name"]="Observed inflated float, crest membrane, independent articulated traced tentacles"
  for i,m in enumerate(self.j["materials"]):
   m["name"]="Translucent source projected gas float and crest" if i==0 else "Source projected visible tentacle tissue"
   m["pbrMetallicRoughness"]["roughnessFactor"]=.26 if i==0 else .61
   if i==0:m["pbrMetallicRoughness"]["baseColorFactor"]=[1,1,1,.73];m["alphaMode"]="BLEND";m["doubleSided"]=False
  super().save(path)
def combine(meshes):
 p=np.concatenate([m[0] for m in meshes]);t=np.concatenate([m[1]+o for m,o in zip(meshes,np.cumsum([0]+[len(m[0]) for m in meshes[:-1]]))])
 return p,t,np.concatenate([m[2] for m in meshes]),np.concatenate([m[3] for m in meshes]),np.concatenate([m[4] for m in meshes]),np.concatenate([m[5] for m in meshes]),{k:sum(m[6][k] for m in meshes) for k in ("triangles","boundary_edges","nonmanifold_edges","degenerate_faces","signed_volume")}
def produce(reference,out,species,lod,profiles):
 base.load_deps();d=json.loads(Path(profiles).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-float-tentacle-profile-v1" or sha(reference)!=p["source_sha256"] or Path(reference).stat().st_size!=p["source_bytes"]:raise ValueError("source mismatch")
 im=Image.open(reference)
 if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("source format")
 rgb=np.asarray(im);rows=np.asarray(p["outline_stations"],float);pr=[PchipInterpolator(rows[:,0] if i<2 else rows[:,3],rows[:,[1,2,4,5][i]]) for i in range(4)]
 def params(u,pr):return base.params(u,pr,p)
 def proj(x,y,depth=0.):return np.array([depth,(p["side_center"]-y)/p["side_length"],.5-(x-p["side0"])/p["side_length"]])
 def uv(q):return [(p["side0"]+(.5-q[2])*p["side_length"])/1253.,(p["side_center"]-q[1]*p["side_length"])/1253.]
 def rigid(i):return lambda q:([i,0,0,0],[1.,0.,0.,0.])
 bones=[("root",None,[0,0,0]),("float",0,[0,0,0])]
 body=core.body(pr,lod,params,1.,lambda u:rigid(1)(None));body=body[:3]+(np.array([uv(q) for q in body[0]]),)+body[4:]
 # A closed thin crest loft is separately derived from visible upper and base landmarks.
 cr=np.array(p["crest"],float);top=PchipInterpolator(cr[:,0],cr[:,1]);bottom=PchipInterpolator(cr[:,0],cr[:,2]);K=12 if lod=="pc" else 8;nr=84 if lod=="pc" else 44
 pts=[];tri=[]
 for i,x in enumerate(np.linspace(cr[0,0]+.4,cr[-1,0]-.4,nr)):
  a=float(top(x));b=float(bottom(x));h=max(1.,(b-a)/2)
  for th in np.arange(K)*2*np.pi/K:pts.append(proj(x,(a+b)/2+h*np.sin(th),max(.002,h/p["side_length"]*.13)*np.cos(th)))
 for i in range(nr-1):
  for k in range(K):a=i*K+k;b=i*K+(k+1)%K;c=a+K;dd=b+K;tri.extend([[a,c,b],[b,c,dd]])
 for i in (0,nr-1):
  c=len(pts);pts.append(np.mean(pts[i*K:(i+1)*K],0))
  for k in range(K):a=i*K+k;b=i*K+(k+1)%K;tri.append([c,a,b] if i==0 else [c,b,a])
 pos,tr,norm,met=core.closed_metrics(pts,tri,"crest");crest=(pos,tr,norm,np.array([uv(q) for q in pos]),np.tile([1,0,0,0],(len(pos),1)),np.tile([1.,0.,0.,0.],(len(pos),1)),met)
 def inside(q):
  u=.5-q[2]
  if not 0<=u<=1:return False
  yc,yr,xr=params(u,pr);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<=1.04
 # Independent observed side/dorsal silhouettes of inflated body + ridge.
 fits={}
 for view,(x0,x1,y0,y1) in {"side":(45,680,0,283),"dorsal":(680,1220,0,290)}.items():
  source=rgb[y0:y1,x0:x1].astype(float);m=source.max(2)-source.min(2)>9
  m=binary_fill_holes(binary_closing(m,iterations=2));lab,n=label(m);counts=np.bincount(lab.ravel());counts[0]=0;m=lab==counts.argmax()
  canvas=Image.new("1",(x1-x0,y1-y0));draw=ImageDraw.Draw(canvas)
  for mesh in (body,crest):
   ps,ts=mesh[:2]
   if view=="side":xy=np.c_[p["side0"]+(.5-ps[:,2])*p["side_length"]-x0,p["side_center"]-ps[:,1]*p["side_length"]-y0]
   else:xy=np.c_[p["top0"]+(.5-ps[:,2])*p["top_length"]-x0,p["top_center"]+ps[:,0]*p["top_length"]-y0]
   for f in ts:draw.polygon([tuple(q) for q in xy[f]],fill=1)
  rendered=np.asarray(canvas);fits[view]=float((rendered&m).sum()/(rendered|m).sum())
 if min(fits.values())<.82:raise ValueError("float source silhouette mismatch "+str(fits))
 crest_contacts=sum(inside(q) for q in crest[0])
 if crest_contacts<10:raise ValueError("crest detached")
 # Visible chromatic side traces, not inferred entire colony. Snap to actual
 # source blue pixels only within a bounded local corridor and record errors.
 rgbf=rgb.astype(float);fg=(rgbf[:,:,2]-rgbf[:,:,0]>11)&(rgbf[:,:,2]-rgbf[:,:,1]>6);fg[:250]=False;fg[:,410:]=False
 dist,nearest=distance_transform_edt(~fg,return_indices=True)
 meshes=[];trace=[]
 for k,s in enumerate(p["tentacles"]):
  xy=np.asarray(s["path"],float);ys=np.linspace(xy[0,1],xy[-1,1],max(13,int((xy[-1,1]-xy[0,1])/(9 if lod=="pc" else 15))))
  xs=PchipInterpolator(xy[:,1],xy[:,0])(ys);raw=np.c_[xs,ys];rxy=np.rint(raw).astype(int).clip(0,1253);errors=dist[rxy[:,1],rxy[:,0]]
  if float(np.mean(errors<=15))<.70:raise ValueError("unverified trace "+str(k)+" "+str(float(np.mean(errors<=15))))
  observed=raw.copy()
  for i,(x,y) in enumerate(rxy):
   if i and errors[i]<=15:
    near=np.array([nearest[1,y,x],nearest[0,y,x]],float)
    observed[i]=raw[i]+np.clip(near-raw[i],-7,7)*.55
  # Root seating uses the observed inflated float lower outline and measured
  # source footprint; depth fan stays inside independent dorsal envelope.
  rootx=float(observed[0,0]);u=(rootx-p["side0"])/p["side_length"];yc,yr,xr=params(u,pr)
  depth=float(np.clip(s["depth"],-xr*.60,xr*.60));root_y=yc-yr*.58
  points=np.array([proj(x,y,depth*(1+.08*math.sin(i*.22+k))) for i,(x,y) in enumerate(observed)]);points[0]=[depth,root_y,.5-u]
  cuts=np.rint(np.linspace(0,len(points)-1,6)).astype(int);ids=[];parent=1
  for seg in range(5):i=len(bones);ids.append(i);bones.append((f"strand_{k+1}_{seg+1}",parent,points[cuts[seg]].tolist()));parent=i
  # Linear adjacent-joint interpolation by nearest polyline point.
  def skin(q):
   a=int(np.argmin(np.linalg.norm(points-q,axis=1)));z=np.interp(a,cuts,np.arange(6));j=min(int(z),4);f=min(1.,max(0.,z-j))
   return ([ids[j],ids[min(j+1,4)],0,0],[1-f,f,0.,0.])
  r=s["radius_px"]/p["side_length"];rr=np.maximum(r*.25,r*(1-np.linspace(0,.78,len(points))))
  rr[0]=max(rr[0],.0035);m=mesh_tube(f"strand_{k+1}",points,rr,lod,skin,uv)
  contacts=sum(inside(q) for q in m[0])
  if contacts<3:raise ValueError("strand root detached")
  meshes.append((f"strand_{k+1}",m));trace.append({"strand":k+1,"observed_within15px":float(np.mean(errors<=15)),"distance_mean_px":float(errors.mean()),"root_contact_vertices":int(contacts)})
 out.mkdir(parents=True,exist_ok=False);tex=out/"source_float.png";im.save(tex);ft=out/"source_tentacles.png";im.save(ft)
 old_m,old_g=core.motion,core.GLB;core.motion=motion;core.GLB=FloatGLB
 try:glb,metrics=core.export_candidate(out,tex,ft,{"key":p["key"]},bones,combine([body,crest]),meshes,species,CLIPS)
 finally:core.motion,core.GLB=old_m,old_g
 rec={"schema":"sea-ledger-float-tentacle-producer-v1","species":species,"asset_key":p["key"],"source_sha256":sha(reference),"profile_sha256":sha(profiles),"lod":lod,"geometry":metrics,"triangles":sum(x["triangles"] for x in metrics.values()),"bone_count":len(bones),"clips":list(CLIPS),"source_float_silhouette_iou":fits,"visible_trace_metrics":trace,"crest_root_contact_vertices":int(crest_contacts),"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"source_limitations":p["limitations"]}
 (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",default="manowar_jelly");q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.species,q.lod,q.profiles)))

#!/usr/bin/env python3
"""One bounded source-traced folded-wing/tail correction, review only."""
import argparse,json,math,struct
from pathlib import Path
import numpy as np
from birds import compact_galliform_source as core
from birds import oriental_turtle_dove_source as base

# Trace the visible folded-wing boundary in the exact normalized side panel.
# This is manually observed from the source, not an inferred hidden feather boundary.
WING_TRACE=np.array([[371,193],[395,177],[431,169],[476,181],[521,197],[569,219],
 [614,244],[657,265],[683,281],[713,295],[727,307],[713,320],[675,327],
 [630,329],[580,328],[530,328],[482,325],[434,315],[403,296],[381,270],[367,236],[367,210]])
WING_CENTER=np.array([530.,250.])
# Outer tail is observed in the unoccluded source right of x=727.
# The proximal values are approximate continuity under overlapping wings, not exact measurements.
TAIL_X=np.array([628,680,727,750,780,810,829,835])
TAIL_UP=np.array([318,324,327,337,348,360,369,372])
TAIL_DOWN=np.array([339,347,352,361,374,380,377,373])

def ray_hit(deg):
 d=np.array([math.cos(deg),math.sin(deg)]);c=WING_CENTER
 result=[]
 for p,q in zip(WING_TRACE,np.roll(WING_TRACE,-1,axis=0)):
  e=q-p;M=np.column_stack((d,-e))
  if abs(np.linalg.det(M))<1e-10:continue
  t,u=np.linalg.solve(M,p-c)
  if t>=0 and -1e-7<=u<=1+1e-7:result.append(t)
 if not result:raise ValueError("folded wing trace ray misses")
 return c+d*min(result)

class CorrectedDove(base.Dove):
 def __init__(self,v,p,lod):
  super().__init__(v,p,lod)
  # Both source side feet are visible, separated fore/aft by about 42px.
  # Right foot is the front-visible foot in the side panel; left foot is further forward.
  # The hip position remains at original source-derived body anchor.
  for n in self.rest:
   if n.endswith("_L") and (n.startswith(("knee","hock","foot","toe"))):
    self.rest[n][2]+=42*self.ss
  self.morphs={}
 def fold_surface(self,xy,sign,face,rad):
  p=self.side_world(xy)
  yy,zc,zr,xc=self.body_envelope
  c=float(np.interp(p[1],yy,zc));r=float(np.interp(p[1],yy,zr));w=float(np.interp(p[1],yy,xc))
  u=(p[2]-c)/max(r,.001)
  surface=w*math.sqrt(max(0.,1.-u*u))
  # Width narrows where the observed folded wing overlaps tail behind core loft.
  rear=max(0.,(xy[0]-600)/127.)
  relief=max(.004,surface)*max(.23,1.-.66*rear)
  p[0]=sign*(relief + (0.0016 if face==0 else -0.0011)*(.42+.58*(1-rad*rad)))
  return p
 def wings(self,out):
  super().wings(out)
  for i,part in enumerate(self.parts):
   name,p,t,n,bone,material,uv,weights=part
   if name.startswith("observed dorsal wing"):
    lab=name[-1];sign=1 if lab=="L" else -1
    count=60 if not self.mobile else 32;rings=8 if not self.mobile else 4
    folded=[]
    for face in (0,1):
     folded.append(self.fold_surface(WING_CENTER,sign,face,0))
     for k in range(1,rings+1):
      rad=k/rings
      for j in range(count):
       th=j*2*math.pi/count
       # Spread dorsal +x is toward tail for L, reversed for R.
       xy=WING_CENTER+(ray_hit(th if sign==1 else math.pi-th)-WING_CENTER)*rad
       folded.append(self.fold_surface(xy,sign,face,rad))
    f=np.array(folded)
   elif name=="observed compact tail outline":
    # Tail fan maintains measured length and side thickness; folds narrower at rest.
    x0,y0,_,_=self.d[2];dy=self.d[1].shape[0]-1
    sx=628+(uv[:,1]*dy+y0-755)/(959-755)*(835-628)
    sx=np.clip(sx,628,835)
    top=np.interp(sx,TAIL_X,TAIL_UP);bottom=np.interp(sx,TAIL_X,TAIL_DOWN)
    mid=(top+bottom)*.5;half=(bottom-top)*.5
    count=60 if not self.mobile else 32;rings=8 if not self.mobile else 4
    vertper=1+count*rings
    f=p.copy()
    for j in range(len(f)):
     face=0 if j<vertper else 1
     f[j,0]=p[j,0]*.47
     f[j,1]=(self.ground-mid[j]+(1 if face==0 else -1)*half[j]*.8)*self.ss
     f[j,2]=(self.origin-sx[j])*self.ss
   else:continue
   # A closed shape and verified normals are required after the trace correction.
   f,tf,nf=core.closed_mesh(f,t)
   if not np.array_equal(tf,t):
    # Keep winding consistent in both rest and deployed targets.
    t=tf;n=core.norm(p,t)
   self.morphs[i]=(p.copy(),n.copy())
   self.parts[i]=(name,f,t,nf,bone,material,uv,weights)
 def write(self,out,lod):
  result=super().write(out,lod)
  file=out/result["file"];raw=file.read_bytes();jl=struct.unpack_from("<I",raw,12)[0]
  doc=json.loads(raw[20:20+jl]);bl=struct.unpack_from("<I",raw,20+jl)[0];binary=raw[28+jl:28+jl+bl]
  g=core.GLB("dove exact-source folded correction");g.j=doc;g.raw=bytearray(binary)
  mesh=doc["meshes"][0];mesh["weights"]=[0.0];mesh["extras"]={"targetNames":["deployed_source_dorsal"]}
  for i,primitive in enumerate(mesh["primitives"]):
   part=self.parts[i];f=part[1];nf=part[3]
   if i in self.morphs:
    p,n=self.morphs[i];d=p-f;dn=n-nf
   else:d=np.zeros_like(f);dn=np.zeros_like(nf)
   primitive["targets"]=[{"POSITION":g.acc(d.astype("<f4"),"VEC3",5126,34962,True),
                          "NORMAL":g.acc(dn.astype("<f4"),"VEC3",5126,34962)}]
  node=next(i for i,v in enumerate(doc["nodes"]) if v.get("mesh")==0)
  for anim in doc["animations"]:
   clip=anim["name"];duration=core.CLIPS[clip][0]
   tt=np.linspace(0,duration,max(20,int(duration*60)+1),dtype="<f4")
   weights=[]
   for t in tt/duration:
    u=float(t);S=core.mathrig.smooth
    weights.append(1. if clip in ("Fly_Flap","Fly_Glide") else S(u) if clip in ("Fly_Takeoff","Flee_Start") else 1-S(u) if clip=="Fly_Land" else 0.)
   ti=g.acc(tt,"SCALAR",5126,mm=True);wi=g.acc(np.asarray(weights,dtype="<f4"),"SCALAR",5126)
   anim["samplers"].append({"input":ti,"output":wi,"interpolation":"LINEAR"})
   anim["channels"].append({"sampler":len(anim["samplers"])-1,"target":{"node":node,"path":"weights"}})
  g.save(file);result["sha256"]=core.sha(file);result["bytes"]=file.stat().st_size
  return result

def produce(reference,profile,out,lod):
 p=json.loads(profile.read_text());v=base.views(reference,p)
 if p["runtime_species"]!="pigeon" or p["species"]!="Streptopelia orientalis" or p["visual_approval"] or p["production_activation"]:raise ValueError("wrong profile")
 out.mkdir(parents=True,exist_ok=False)
 b=CorrectedDove(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS
 core.CLIPS={**old,"Walk":(.79,True),"Run":(.5,True),"Fly_Takeoff":(.72,False),"Fly_Flap":(.40,True),"Fly_Glide":(.8,True),"Fly_Land":(.74,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-turtle-dove-folded-correction-review-v1","source_sha256":core.sha(reference),"profile_sha256":core.sha(profile),"lod":lod,**r,"observations":{"wing_trace":WING_TRACE.tolist(),"tail_x":TAIL_X.tolist(),"tail_upper":TAIL_UP.tolist(),"tail_lower":TAIL_DOWN.tolist(),"side_foot_separation_px":42,"deployment":"morph restores exact prior dorsal skin geometry; source rig unchanged except measured left leg offset"},"visual_approval":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
 return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profile",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profile,x.output,x.lod)))

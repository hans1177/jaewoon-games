#!/usr/bin/env python3
"""Source-bound bivalve candidate, initially the exact oyster original.
Separate watertight articulated valves. Hidden shell thickness and flesh are
explicit inferred geometry, not a reconstructed scan or visual approval.
"""
import argparse, hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import binary_fill_holes,binary_closing,label,distance_transform_edt
from fish_gltf import GLB
from swim_motion import quat_axis

PROFILE={"oyster":{"key":"zoo_oyster","sha":"f608c4bbde43f38e0dcf1c05620c9c6775a19d64f2567b039f092b15ba3cb691","size":(1254,1254),"length_m":.18}}
CLIPS={"Idle":(4.,4.,7.,4.),"Open":(1.8,4.,58.,58.),"Inspect_Open":(3.,58.,62.,58.),"Close":(1.4,58.,4.,4.),"Alert_Close":(.8,58.,4.,4.)}
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def isolate(rgb,box):
 x0,y0,x1,y1=box;a=rgb[y0:y1,x0:x1].astype(float)/255
 mask=(a.max(2)-a.min(2)>.047)&(a.min(2)<.82)
 lab,n=label(binary_fill_holes(binary_closing(mask,iterations=2)));counts=np.bincount(lab.ravel());counts[0]=0
 m=lab==counts.argmax(); yy,xx=np.where(m)
 if len(xx)<10000:raise ValueError("shell panel absent")
 return m,[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]
def measure(rgb):
 dm,db=isolate(rgb,(0,0,456,722))
 sm,sb=isolate(rgb,(465,198,1254,498))
 if db[3]-db[1]<650 or db[2]-db[0]<350 or sb[2]-sb[0]<690:raise ValueError("exact shell views unavailable")
 yy,xx=np.where(dm);hinge_x=float(np.median(xx[yy>=db[3]-15]));hinge_y=float(db[3]);cy=float(yy.mean());cx=float(xx.mean())
 # Side seam is photographed closed, measured silhouette each longitudinal
 # station. Upper/lower asymmetry is source-derived; seam is approximately y=135.
 xs=np.arange(sb[0]+1,sb[2])
 lows=[];highs=[]
 for x in xs:
  ys=np.flatnonzero(sm[:,x]);lows.append(float(ys[0]) if len(ys) else np.nan);highs.append(float(ys[-1]) if len(ys) else np.nan)
 valid=np.isfinite(lows)&np.isfinite(highs)
 if valid.sum()<.95*len(xs):raise ValueError("incomplete side contour")
 xs=xs[valid];lo=np.array(lows)[valid];hi=np.array(highs)[valid]
 return dm,db,(cx,cy),(hinge_x,hinge_y),(xs,lo,hi,sb)
def profiles(dm,db,center,count):
 cx,cy=center;theta=np.arange(count)*2*math.pi/count;rr=np.arange(0,500,.5)
 edge=[]
 for angle in theta:
  x=np.rint(cx+rr*np.cos(angle)).astype(int);y=np.rint(cy+rr*np.sin(angle)).astype(int)
  valid=(x>=0)&(x<dm.shape[1])&(y>=0)&(y<dm.shape[0])
  hit=np.zeros(len(rr),bool);hit[valid]=dm[y[valid],x[valid]]
  idx=np.flatnonzero(hit)
  if not len(idx) or idx[0]!=0:raise ValueError("invalid radial shell outline")
  # Preserve observed whole silhouette; minute concavities below profile resolution are inferred.
  edge.append(rr[idx[-1]]-.1)
 return theta,np.asarray(edge)
def normal_mesh(p,t):
 p=np.asarray(p);t=np.asarray(t);a=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
 vol=float(np.sum(np.einsum("ij,ij->i",p[t[:,0]],np.cross(p[t[:,1]],p[t[:,2]])))/6)
 if vol<0:t=t[:,::-1].copy();a=-a
 n=np.zeros_like(p)
 for i in range(3):np.add.at(n,t[:,i],a)
 lengths=np.linalg.norm(n,axis=1)
 edge=np.sort(np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]])),1);_,ct=np.unique(edge,axis=0,return_counts=True)
 if np.any(ct!=2) or np.any(np.linalg.norm(a,axis=1)<1e-14) or np.any(lengths<1e-14):raise ValueError("non-watertight or degenerate valve")
 return p,t,n/lengths[:,None],{"triangles":len(t),"boundary_edges":int(np.sum(ct==1)),"nonmanifold_edges":int(np.sum(ct>2)),"volume_m3":abs(vol)}
def valve(dm,db,center,hinge,side,upper,lod):
 sectors,rings=(128,28) if lod=="pc" else (72,15)
 theta,edge=profiles(dm,db,center,sectors)
 cx,cy=center;hx,hy=hinge;xs,lo,hi,sb=side
 size=PROFILE["oyster"]["length_m"];scale=size/(db[3]-db[1]);sign=1 if upper else -1
 p=[];uv=[];faces=[[],[],[]];ringids=[]
 def point(x,y,r,outer):
  z=max(.0005,(hy-y)*scale);xx=(x-hx)*scale
  f=float(np.clip(z/size,0,1)); px=sb[0]+f*(sb[2]-sb[0]); seam=137.0
  height=(seam-np.interp(px,xs,lo)) if upper else (np.interp(px,xs,hi)-seam)
  height=max(4.,height)*size/(sb[2]-sb[0]); broad=max(0,1-r*r)**.64
  # Closed edge clearance is submillimetre; rigid valves do not intersect.
  rough=(.00025*math.sin(41*r+7*math.sin(3*math.atan2(y-cy,x-cx))))*broad if outer else 0
  h=.0005+height*broad+rough
  if outer:h+=.0009*(.45+.55*broad)
  return [xx,sign*h,z],[(x-db[0])/(db[2]-db[0]),(y-db[1])/(db[3]-db[1])]
 for outer in (True,False):
  ids=[];idx=len(p);a,b=point(cx,cy,0,outer);p.append(a);uv.append(b)
  for ir in range(1,rings+1):
   r=ir/rings;start=len(p);ids.append(list(range(start,start+sectors)))
   for i,th in enumerate(theta):
    x=cx+r*edge[i]*math.cos(th);y=cy+r*edge[i]*math.sin(th)
    a,b=point(x,y,r,outer);p.append(a);uv.append(b)
  tris=faces[0 if outer else 1]
  for i in range(sectors):
   j=(i+1)%sectors;tris.append([idx,ids[0][i],ids[0][j]] if outer else [idx,ids[0][j],ids[0][i]])
   for k in range(rings-1):
    a,b,c,d=ids[k][i],ids[k][j],ids[k+1][i],ids[k+1][j]
    tris.extend([[a,c,d],[a,d,b]] if outer else [[a,d,c],[a,b,d]])
  ringids.append(ids[-1])
 for i in range(sectors):
  j=(i+1)%sectors;a,b=ringids[0][i],ringids[0][j];c,d=ringids[1][i],ringids[1][j]
  faces[2].extend([[a,c,d],[a,d,b]])
 sizes=[len(t) for t in faces];p,t,n,stats=normal_mesh(p,np.concatenate(faces));return p,t,n,np.asarray(uv),sizes,stats
def texture(rgb,dm,db,out):
 nearest=distance_transform_edt(~dm,return_distances=False,return_indices=True);ext=rgb[:dm.shape[0],:dm.shape[1]][nearest[0],nearest[1]]
 a,b,c,d=db; ext=Image.fromarray(ext[b:d+1,a:c+1]).resize((512,768),Image.Resampling.LANCZOS);ext.save(out/"exterior.png")
 # Pearl region sampled directly from open upper valve interior; perspective
 # and hidden lower valve texture are approximated, not asserted measured.
 inn=Image.fromarray(rgb[716:805,565:745]).resize((512,768),Image.Resampling.LANCZOS);inn.save(out/"nacre.png")
 return out/"exterior.png",out/"nacre.png"
def produce(reference,out,species,lod):
 pr=PROFILE[species]
 if sha(reference)!=pr["sha"]:raise ValueError("exact source hash mismatch")
 im=Image.open(reference)
 if im.mode!="RGB" or im.size!=pr["size"]:raise ValueError("source format mismatch")
 rgb=np.asarray(im);dm,db,center,hinge,side=measure(rgb)
 out.mkdir(parents=True,exist_ok=False)
 g=GLB("Sea Ledger source-bound bivalve v1");j=g.j;t0,t1=texture(rgb,dm,db,out)
 tx0=g.tx(t0,"image/png");tx1=g.tx(t1,"image/png")
 j["materials"]=[{"name":"Observed outer shell texture; lower surface inferred","pbrMetallicRoughness":{"baseColorTexture":{"index":tx0},"metallicFactor":0,"roughnessFactor":.80}},{"name":"Observed nacre sample; inferred interior projection","pbrMetallicRoughness":{"baseColorTexture":{"index":tx1},"metallicFactor":0,"roughnessFactor":.31}}]
 j["nodes"]=[{"name":pr["key"],"children":[1]},{"name":"root","children":[2,3]},{"name":"lower_valve_hinge"},{"name":"upper_valve_hinge"}]
 ib=np.tile(np.eye(4),(3,1,1))
 j["skins"]=[{"joints":[1,2,3],"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)}]
 metrics={}
 for upper in (False,True):
  p,t,n,uv,sizes,st=valve(dm,db,center,hinge,side,upper,lod);key="upper" if upper else "lower"
  metrics[key]=st;jo=np.zeros((len(p),4),dtype="u1");jo[:,0]=2 if upper else 1;we=np.zeros((len(p),4),dtype="<f4");we[:,0]=1
  att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo,"VEC4",5121,34962),"WEIGHTS_0":g.acc(we,"VEC4",5126,34962)}
  primitives=[];off=0
  for count,mat in zip(sizes,(0,1,0)):
   primitives.append({"attributes":att,"indices":g.acc(t[off:off+count].reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat});off+=count
  j["meshes"].append({"name":key+" rigid shell valve","primitives":primitives});j["nodes"].append({"name":key+" shell","mesh":len(j["meshes"])-1,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
 for name,(duration,start,peak,end) in CLIPS.items():
  tt=np.linspace(0,duration,int(duration*30)+1,dtype="<f4")
  angles=[]
  for z in tt/duration:
   u=float(z)*2 if z<.5 else (float(z)-.5)*2
   s=u*u*(3-2*u);a=(start+(peak-start)*s) if z<.5 else (peak+(end-peak)*s)
   angles.append(quat_axis(-math.radians(a),0))
  ti=g.acc(tt,"SCALAR",5126,mm=True);ai=g.acc(np.asarray(angles,dtype="<f4"),"VEC4",5126)
  j["animations"].append({"name":name,"samplers":[{"input":ti,"output":ai,"interpolation":"LINEAR"}],"channels":[{"sampler":0,"target":{"node":3,"path":"rotation"}}]})
 glb=out/(pr["key"]+"_original.glb");g.save(glb)
 doc={"schema":"sea-ledger-bivalve-candidate-v1","species":species,"asset_key":pr["key"],"source_sha256":sha(reference),"source_bytes":reference.stat().st_size,"lod":lod,"glb":glb.name,"glb_sha256":sha(glb),"geometry":metrics,"clips":list(CLIPS),"hinge_m":[0,0,0],"dorsal_bounds":db,"side_bounds":side[3],"approximation":"Valve thickness, underside, lower nacre and perspective-derived interior are inferred; soft organism anatomy not produced. Shell-only candidate, not whole living oyster.","visual_approval":False,"production_activation":False,"native_render_verified":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(doc,indent=2)+"\n");return doc
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=tuple(PROFILE),required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.species,a.lod)))

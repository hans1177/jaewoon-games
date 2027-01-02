#!/usr/bin/env python3
"""Source-driven cephalopod family: calibrated mantle loft, articulated tapered
appendage chains and paired ventral suckers. Only exact observed arm profiles
are eligible. No guessed squid/cuttlefish placeholder, no game asset writes.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt,binary_fill_holes
from fish_gltf import GLB
from swim_motion import quat_axis

# Corrected ventral image coordinates, eight individually traced arm centerlines.
# Radius cap anchors (pixels) constrain source foreground distance near web/body.
# Dorsal shell/skin source and actual side mantle thickness inform unseen depth;
# they are not a physical scan or hidden-anatomy guarantee.
PROFILES={"octopus":{
 "source_sha":"c50664ad4cfcfc7f1d0e5cc78a451cc976caa2d5aa35877923455a6a81d387a7",
 "ventral_sha":"994636dffba5d2bbf851e68d028edffc6313b8c0542c3158ad91fc7c4bfab69c",
 "center":[627,575],"scale":.001,
 "mantle":[[520,45,32],[575,88,47],[650,111,53],[740,132,65],[820,142,79],[900,137,73],[970,108,62],[1030,66,44],[1080,22,19],[1090,4,4]],
 "mantle_dorsal_source_crop":[510,280,735,685],
 "arms":[
 [[590,510,48],[536,433,45],[482,352,42],[441,265,38],[371,173,29],[294,127,18],[230,159,10],[219,191,4],[229,198,2]],
 [[552,544,47],[449,487,43],[359,426,38],[279,363,30],[190,328,20],[110,342,12],[60,389,8],[48,421,4],[64,430,2]],
 [[550,609,48],[439,639,43],[339,650,38],[236,621,31],[149,623,22],[79,656,13],[53,703,8],[54,738,4],[70,746,2]],
 [[581,649,46],[520,744,42],[444,820,35],[347,860,31],[251,900,23],[183,954,16],[149,1009,10],[160,1056,5],[190,1061,2]],
 [[664,510,48],[718,433,45],[772,352,42],[813,265,38],[883,173,29],[960,127,18],[1024,159,10],[1035,191,4],[1025,198,2]],
 [[702,544,47],[805,487,43],[895,426,38],[975,363,30],[1064,328,20],[1144,342,12],[1194,389,8],[1206,421,4],[1190,430,2]],
 [[704,609,48],[815,639,43],[915,650,38],[1018,621,31],[1105,623,22],[1175,656,13],[1201,703,8],[1200,738,4],[1184,746,2]],
 [[673,649,46],[734,744,42],[810,820,35],[907,860,31],[1003,900,23],[1071,954,16],[1105,1009,10],[1094,1056,5],[1064,1061,2]]],
 "arm_count":8,"tentacle_count":0,
 "limitations":"Corrected ventral has eight continuous arms, dorsal source eight; side and dorsal scales not physically registered. Sucker interiors, depth, web/mantle joins and hidden organs inferred; original invalid lower ventral not used."
}}
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def normal(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def foreground(im):
 bg=np.median(im[:32,:32].reshape(-1,3),0);return binary_fill_holes(np.max(np.abs(im-bg),axis=2)>25/255)
def filled(im,m):
 ii=distance_transform_edt(~m,return_distances=False,return_indices=True);return im[ii[0],ii[1]]
def produce(species,source,ventral,out,lod):
 p=PROFILES[species];out=Path(out);out.mkdir(parents=True,exist_ok=False)
 if (sha(source),sha(ventral))!=(p["source_sha"],p["ventral_sha"]):raise ValueError("exact cephalopod source changed")
 d=np.asarray(Image.open(source).convert("RGB"),float)/255;v=np.asarray(Image.open(ventral).convert("RGB"),float)/255
 if d.shape!=(1254,1254,3) or v.shape!=(1254,1254,3):raise ValueError("unmeasured source dimensions")
 m=foreground(v);dist=distance_transform_edt(m);cx,cy=p["center"];scale=p["scale"]
 pc=lod=="pc";nr=25 if pc else 15;nth=17 if pc else 11;arm_samples=45 if pc else 27;arm_rad=13 if pc else 9;cup_n=12 if pc else 6;cup_rad=9 if pc else 7
 if len(p["arms"])!=p["arm_count"]+p["tentacle_count"]:raise ValueError("appendage count mismatch")
 # Every path's interior must be in its real silhouette; tips may be thin
 # and below contrast, bounded endpoint extrapolation is documented.
 for row in p["arms"]:
  hits=sum(bool(m[int(y),int(x)]) for x,y,r in row[:-2])
  if hits<len(row)-3:raise ValueError("unregistered source appendage path")
 # Existing fish exporter accepts artwork JPEG. Use exact observed corrected
 # ventral fill and original dorsal crop; no erroneous prior lower ventral.
 fm=filled(v,m);size=1024 if pc else 512
 Image.fromarray(np.uint8(np.clip(fm,0,1)*255+.5)).resize((size,size)).save(out/"ventral.jpg",quality=90)
 x0,y0,x1,y1=p["mantle_dorsal_source_crop"];crop=d[y0:y1,x0:x1]
 Image.fromarray(np.uint8(np.clip(filled(crop,foreground(crop)),0,1)*255+.5)).resize((size,size//2)).save(out/"mantle.jpg",quality=90)
 xyz=lambda x,y,depth=0:np.array([(x-cx)*scale,depth*scale,(cy-y)*scale])
 bones=[("root",None,[0,0,0]),("mantle",0,xyz(cx,750).tolist())];chains=[];curves=[]
 for index,anchors in enumerate(p["arms"]):
  q=np.asarray(anchors,float);s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q[:,:2],axis=0),axis=1))];s/=s[-1]
  x,y,r=(PchipInterpolator(s,q[:,j]) for j in range(3));curves.append((x,y,r))
  chain=[]
  for j,t in enumerate(np.linspace(0,.9,4)):
   pa=chain[-1] if chain else 0;chain.append(len(bones));bones.append((f"arm_{index+1}_{j+1}",pa,xyz(x(t),y(t),4*math.sin(math.pi*t)).tolist()))
  chains.append(chain)
 def bind(chain,t):
  u=float(np.clip(t/.9*3,0,3));i=min(2,int(u));f=u-i
  return (chain[i],chain[i+1],0,0),(1-f,f,0,0)
 parts=[]
 def mesh(name,positions,tri,uv,joints,weights,mat):
  P=np.asarray(positions,float);T=np.asarray(tri,np.uint32);N=np.zeros_like(P)
  faces=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
  if np.any(np.linalg.norm(faces,axis=1)<1e-12):raise ValueError("degenerate source mesh")
  for i in range(3):np.add.at(N,T[:,i],faces)
  if np.any(np.linalg.norm(N,axis=1)<1e-12):raise ValueError("missing mesh normal")
  parts.append((name,P,T,normal(N),np.asarray(uv),np.asarray(joints),np.asarray(weights),mat))
 def orient_closed(P,T):
  q=np.asarray(P);t=np.asarray(T);vol=float(np.sum(np.einsum("ij,ij->i",q[t[:,0]],np.cross(q[t[:,1]],q[t[:,2]]))))
  return t[:,::-1] if vol<0 else t
 def caps(P,T,U,J,W,n,rad,bindfn):
  for i,rev in ((0,True),(n-1,False)):
   start=i*rad;cap=len(P);P.append(np.mean(P[start:start+rad-1],axis=0));U.append((.5,.5));j,w=bindfn(i/(n-1));J.append(j);W.append(w)
   for k in range(rad-1):
    rr=(cap,start+k,start+k+1);T.append(rr[::-1] if rev else rr)
 # Closed mantle/head continuous axial loft, actual visible width anchors,
 # depth inferred oblate ellipsoid from side body form. Arm sockets overlap
 # the head rather than pretend to be a watertight printing master.
 profile=np.asarray(p["mantle"],float);yu,yd=profile[0,0],profile[-1,0];width,depth=(PchipInterpolator(profile[:,0],profile[:,i]) for i in (1,2))
 P=[];T=[];U=[];J=[];W=[]
 for i,y0 in enumerate(np.linspace(yu,yd,nr)):
  for j in range(nth):
   th=j/(nth-1)*2*np.pi
   P.append(xyz(cx+width(y0)*math.sin(th),y0,depth(y0)*math.cos(th)));U.append((j/(nth-1),i/(nr-1)));J.append((1,0,0,0));W.append((1,0,0,0))
 for i in range(nr-1):
  for j in range(nth-1):
   a=i*nth+j;b=a+nth;T.extend([(a,b+1,b),(a,a+1,b+1)])
 caps(P,T,U,J,W,nr,nth,lambda t:((1,0,0,0),(1,0,0,0)));mesh("mantle",P,orient_closed(P,T),U,J,W,0)
 # Eight independently articulated flexible arms from source centerlines.
 # Taper derives foreground EDT within measured anchor cap and smooth profile.
 for index,(x,y,r) in enumerate(curves):
  chain=chains[index];P=[];T=[];U=[];J=[];W=[]
  def pos(t):
   a,b=float(x(t)),float(y(t));der=normal(np.array([x.derivative()(t),y.derivative()(t)]));n=np.array([-der[1],der[0]])
   obs=dist[int(np.clip(b,0,1253)),int(np.clip(a,0,1253))]
   width=float(np.clip(obs,max(1.,r(t)*.45),r(t)*1.15))
   return a,b,n,width
  for i,t in enumerate(np.linspace(0,1,arm_samples)):
   a,b,n,wr=pos(t)
   for j in range(arm_rad):
    th=j/(arm_rad-1)*2*np.pi;l=wr*math.sin(th);P.append(xyz(a+n[0]*l,b+n[1]*l,wr*.62*math.cos(th)+4*math.sin(math.pi*t)));U.append(((a+n[0]*l)/1254,(b+n[1]*l)/1254));jo,we=bind(chain,t);J.append(jo);W.append(we)
  for i in range(arm_samples-1):
   for j in range(arm_rad-1):
    a=i*arm_rad+j;b=a+arm_rad;T.extend([(a,b+1,b),(a,a+1,b+1)])
  caps(P,T,U,J,W,arm_samples,arm_rad,lambda t:bind(chain,t));mesh(f"arm_{index+1}",P,orient_closed(P,T),U,J,W,1)
  # Explicit paired suction cup rings sampled along visible interior arm rows.
  # Geometry is open at cup lip and closed at its recessed center; physical
  # suction/mechanics and precise specimen sucker counts not asserted.
  Ps=[];Ts=[];Us=[];Js=[];Ws=[]
  for t in np.linspace(.15,.89,cup_n):
   a,b,n,wr=pos(t);tangent=np.array([n[1],-n[0]])
   for sign in (-1,1):
    anchor=np.array([a,b])+sign*n*wr*.42;radius=wr*.28;dep=-wr*.55
    start=len(Ps)
    for rr,dh in ((1,0),(.70,-radius*.35),(.35,-radius*.13)):
     for j in range(cup_rad):
      th=j/(cup_rad-1)*2*np.pi;xy=anchor+radius*rr*(n*math.cos(th)+tangent*math.sin(th));Ps.append(xyz(*xy,dep+dh));Us.append((xy[0]/1254,xy[1]/1254));jo,we=bind(chain,t);Js.append(jo);Ws.append(we)
    for k in range(2):
     for j in range(cup_rad-1):
      aa=start+k*cup_rad+j;bb=aa+cup_rad;Ts.extend([(aa,aa+1,bb+1),(aa,bb+1,bb)])
    cap=len(Ps);Ps.append(xyz(*anchor,dep));Us.append(tuple(anchor/1254));jo,we=bind(chain,t);Js.append(jo);Ws.append(we)
    for j in range(cup_rad-1):Ts.append((cap,start+2*cup_rad+j+1,start+2*cup_rad+j))
  mesh(f"suckers_{index+1}",Ps,Ts,Us,Js,Ws,2)
 g=GLB("Sea Ledger observed cephalopod profile");j=g.j
 for name,img,double in (("mantle","mantle.jpg",False),("ventral","ventral.jpg",False),("sucker rings","ventral.jpg",True)):
  tx=g.tx(out/img,"image/jpeg");j["materials"].append({"name":name,"doubleSided":double,"pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"metallicFactor":0,"roughnessFactor":.52}})
 j["nodes"].append({"name":"zoo_"+species,"children":[1]})
 for n,pa,o in bones:j["nodes"].append({"name":n,"translation":(np.array(o)-(np.array(bones[pa][2]) if pa is not None else 0)).tolist()})
 for i,(_,pa,__) in enumerate(bones):
  if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
 ib=np.tile(np.eye(4),(len(bones),1,1));ib[:,3,:3]=-np.array([o for _,__,o in bones])
 j["skins"].append({"joints":list(range(1,len(bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
 primitive=[]
 for mat in range(3):
  group=[k for k in parts if k[-1]==mat];offsets=np.cumsum([0]+[len(k[1]) for k in group[:-1]])
  P=np.concatenate([k[1] for k in group]);T=np.concatenate([k[2]+o for k,o in zip(group,offsets)])
  N,U,J,W=(np.concatenate([k[i] for k in group]) for i in (3,4,5,6))
  primitive.append({"attributes":{"POSITION":g.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(U.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(J.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(W.astype("<f4"),"VEC4",5126,34962)},"indices":g.acc(T.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat})
 j["meshes"].append({"name":species,"primitives":primitive});j["nodes"].append({"name":"skinned_cephalopod","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
 clips={"Idle":(3.,.13,True),"Swim_Slow":(2.,.27,True),"Swim_Fast":(1.,.45,True),"Feed":(2.,.34,True),"Alert":(1.,.30,False),"Flee_Start":(.75,.57,False)}
 # Shared quaternion math, cephalopod-specific arm wave and mantle pitch.
 for name,(duration,amp,loop) in clips.items():
  tt=np.linspace(0,duration,round(duration*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
  for bi,(bn,_,__) in enumerate(bones):
   arr=[]
   for t in tt:
    u=float(t/duration);env=1 if loop else math.sin(math.pi*u)
    if bn.startswith("arm"):
     _,n,k=bn.split("_");n,k=int(n),int(k);angle=amp*(k/4)*math.sin(2*math.pi*u-k*.55+n*.42)*env
     axis=0 if n in (1,4,5,8) else 2
    else:angle=.045*math.sin(2*math.pi*u)*env;axis=0
    arr.append(quat_axis(angle,axis))
   ai=g.acc(np.asarray(arr,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":bi+1,"path":"rotation"}})
  j["animations"].append(an)
 model=out/("zoo_"+species+"_original.glb");g.save(model)
 result={"schema":"sea-ledger-cephalopod-candidate-v1","species":species,"lod":lod,"source_sha256":sha(source),"ventral_sha256":sha(ventral),"glb":model.name,"glb_sha256":sha(model),"triangles":sum(len(z[2]) for z in parts),"bones":len(bones),"clips":list(clips),"arm_count":p["arm_count"],"tentacle_count":p["tentacle_count"],"sucker_ring_count":2*cup_n*len(p["arms"]),"status":"REVIEW_HOLD","reason":p["limitations"],"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (out/"receipt.json").write_text(json.dumps(result,indent=2)+"\n");return result
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--species",choices=PROFILES,required=True);a.add_argument("--source",type=Path,required=True);a.add_argument("--ventral",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);p=a.parse_args()
 if "assets" in p.output.resolve().parts:raise SystemExit("candidate scratch only")
 print(json.dumps(produce(p.species,p.source,p.ventral,p.output,p.lod)))


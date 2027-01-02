#!/usr/bin/env python3
"""Source-driven upright curled-tail marine family, independent from fish rig.
Volume from three source silhouettes and explicit measured prehensile-tail path."""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import label,binary_fill_holes,distance_transform_edt,gaussian_filter
from scipy.interpolate import PchipInterpolator
from skimage.measure import marching_cubes
import fast_simplification
from fish_gltf import GLB
from body_master_check import inspect as body_check
PROFILES=json.loads(Path(__file__).with_name("upright_marine_family_profiles.json").read_text())
SUPPORTED=frozenset(PROFILES)
def source_path(sp):return PROFILES[sp]["source_path"]
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def norm(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
def quat(a,axis):
 v=np.zeros(4);v[axis]=math.sin(a/2);v[3]=math.cos(a/2);return v
def mask(im,b):
 x,y,z,w=b;crop=im[y:w,x:z];bg=np.median(crop[:24,:24].reshape(-1,3),0)
 m=np.max(abs(crop.astype(float)-bg),2)>28;l,_=label(m);c=np.bincount(l.ravel());c[0]=0
 out=np.zeros(im.shape[:2],bool);out[y:w,x:z]=binary_fill_holes(l==c.argmax());return out
def spans(row):
 v=np.flatnonzero(row)
 if not len(v):return []
 return [(int(a[0]),int(a[-1])) for a in np.split(v,np.flatnonzero(np.diff(v)>1)+1) if len(a)>=3]
def ear(points):
 pts=np.array(points,float);area=(pts[:,0]*np.roll(pts[:,1],-1)-pts[:,1]*np.roll(pts[:,0],-1)).sum();ids=list(range(len(pts)));tr=[]
 if area<0:ids.reverse()
 def cross(a,b,c):
  q,r=b-a,c-a;return q[0]*r[1]-q[1]*r[0]
 while len(ids)>3:
  for k,b in enumerate(ids):
   a,c=ids[k-1],ids[(k+1)%len(ids)]
   if cross(pts[a],pts[b],pts[c])<=1e-6:continue
   if any(min(cross(pts[a],pts[b],pts[d]),cross(pts[b],pts[c],pts[d]),cross(pts[c],pts[a],pts[d]))>=-1e-6 for d in ids if d not in (a,b,c)):continue
   tr.append((a,b,c));ids.pop(k);break
  else:raise ValueError("fin polygon")
 tr.append(tuple(ids));return np.asarray(tr,np.uint32)
def source_geometry(raw,pr):
 sm,fm,rm=(mask(raw,pr[k]) for k in ("side_crop","front_crop","rear_crop"))
 body=sm.copy();cut=np.asarray(pr["fin_cut"])
 for y in range(int(cut[0,0]),int(cut[-1,0])+1):body[y,int(np.interp(y,cut[:,0],cut[:,1]))+1:]=False
 y0,y1=pr["side_y"];fs=(pr["front_y"][1]-pr["front_y"][0])/(y1-y0);rs=(pr["rear_y"][1]-pr["rear_y"][0])/(y1-y0)
 step=pr["voxel_step"];Y=np.arange(12,1208,step);X=np.arange(-200,208,step);Z=np.arange(70,626,step)
 field=np.full((len(Y),len(X),len(Z)),-1.,np.float32)
 xx,zz=np.meshgrid(X,Z,indexing="ij")
 for i,y in enumerate(Y):
  if y>716:break
  fr=int(round(pr["front_y"][0]+(y-y0)*fs));rr=int(round(pr["rear_y"][0]+(y-y0)*rs))
  if not (0<=fr<raw.shape[0] and 0<=rr<raw.shape[0]):continue
  fx=np.flatnonzero(fm[fr]);rx=np.flatnonzero(rm[rr]);sr=spans(body[y])
  if len(fx)<3 or len(rx)<3 or not sr:continue
  hw=.5*((fx[-1]-fx[0])/2/fs+(rx[-1]-rx[0])/2/rs)
  cx=.5*((fx.mean()-pr["front_axis"])/fs-(rx.mean()-pr["rear_axis"])/rs)
  maxw=max(b-a for a,b in sr)
  for a,b in sr:
   rz=(b-a+1)/2;cz=(a+b)/2;wx=min(hw,max(3.,rz*1.22))
   # Narrow forward snout where the side silhouette separates from neck.
   if len(sr)>1 and cz<290 and y>190:wx=min(wx,max(3.,hw*.34))
   # Source anterior spikes remain slender, never square extrusions.
   val=1-((xx-cx)/wx)**2-((zz-cz)/rz)**2
   field[i]=np.maximum(field[i],np.clip(val,-1,1))
 # Tail is curved in 3D, not a horizontal fish body. Side medial path, asymmetric
 # radii and observed front coil lateral offsets are exact measured landmarks.
 tab=np.asarray(pr["tail"],float);pz=tab[:,0];py=tab[:,1]
 tangent=norm(np.gradient(tab[:,:2],axis=0));side_n=np.c_[-tangent[:,1],tangent[:,0]]
 adjust=(tab[:,3]-tab[:,2])/2
 pz=pz+side_n[:,0]*adjust;py=py+side_n[:,1]*adjust
 px=(tab[:,4]-pr["front_axis"])/fs
 C=np.c_[py,px,pz];rside=(tab[:,2]+tab[:,3])/2;rlat=np.minimum(rside*.70,31.0)
 arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))]
 u=np.linspace(0,arc[-1],120);C=np.stack([PchipInterpolator(arc,C[:,k])(u) for k in range(3)],1)
 R=np.c_[PchipInterpolator(arc,rlat)(u),PchipInterpolator(arc,rside)(u)]
 for a,b,ra,rb in zip(C[:-1],C[1:],R[:-1],R[1:]):
  pad=max(*ra,*rb)+step*2;lo=np.minimum(a,b)-pad;hi=np.maximum(a,b)+pad
  ids=[np.flatnonzero((v>=l)&(v<=h)) for v,l,h in zip((Y,X,Z),lo,hi)]
  if any(not len(i) for i in ids):continue
  grid=np.stack(np.meshgrid(Y[ids[0]],X[ids[1]],Z[ids[2]],indexing="ij"),-1);dr=b-a;length=np.linalg.norm(dr);axis=dr/length
  q=np.clip(np.sum((grid-a)*axis,axis=-1)/length,0,1);p=a+q[...,None]*dr;rad=ra+(rb-ra)*q[...,None]
  e=np.array([0.,1.,0.]);e=norm(e-axis*np.dot(e,axis));n=np.cross(axis,e);dv=grid-p
  val=1-(np.sum(dv*e,axis=-1)/rad[...,0])**2-(np.sum(dv*n,axis=-1)/rad[...,1])**2-(np.sum(dv*axis,axis=-1)/rad[...,1])**2
  ix=np.ix_(*ids);field[ix]=np.maximum(field[ix],np.clip(val,-1,1))
 # Modest one-voxel smoothing avoids staircase triangulation; no invented fins.
 field=gaussian_filter(field,.52)
 verts,faces,_,_=marching_cubes(field,level=0,spacing=(step,step,step));verts+=np.array([Y[0],X[0],Z[0]])
 return verts,faces,C,u,sm,fm,rm,body,fs,rs
def produce(sp,ref,out,lod):
 pr=PROFILES[sp];ref=Path(ref);out=Path(out)
 if sha(ref)!=pr["source_sha256"] or "assets" in out.resolve().parts:raise ValueError("exact source/path mismatch")
 raw=np.asarray(Image.open(ref).convert("RGB"))
 if list(raw.shape)!=pr["source_shape"]:raise ValueError("source dimensions")
 out.mkdir(parents=True,exist_ok=False)
 V,T,C,arc,sm,fm,rm,body,fs,rs=source_geometry(raw,pr)
 # Keep the measured principal body only; isolated sub-voxel silhouette specks
 # are not anatomy. Record removed components and triangle count.
 import scipy.sparse as sparse
 from scipy.sparse.csgraph import connected_components
 ed=np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]);ad=sparse.coo_matrix((np.ones(len(ed)),(ed[:,0],ed[:,1])),shape=(len(V),len(V))).tocsr()
 n,labels=connected_components(ad,directed=False);cnt=np.bincount(labels);keep=labels==cnt.argmax();tkeep=np.all(keep[T],axis=1);removed=int(np.count_nonzero(~tkeep))
 if removed>120:raise ValueError("source volume disconnected beyond tiny specks")
 V=V[keep];idx=np.cumsum(keep)-1;T=idx[T[tkeep]]
 target=pr[lod+"_triangles"];V,T=fast_simplification.simplify(V.astype(np.float64),T.astype(np.int32),target_count=min(target,len(T)-1),agg=pr["simplification_aggressiveness"],preserve_border=True)
 scale=pr["height_m"]/(pr["side_y"][1]-pr["side_y"][0]);origin=np.array([640.,0.,420.])
 def world(p):
  p=np.asarray(p);return np.stack([(p[...,1]-origin[1])*scale,(origin[0]-p[...,0])*scale,(origin[2]-p[...,2])*scale],-1)
 P=world(V);T=np.asarray(T,np.uint32)
 def oriented(P,T):
  volume=float(np.einsum("ij,ij->i",P[T[:,0]],np.cross(P[T[:,1]],P[T[:,2]])).sum()/6)
  if volume<0:T=T[:,::-1].copy()
  N=np.zeros_like(P);F=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
  if np.any(np.linalg.norm(F,axis=1)<1e-14):raise ValueError("degenerate source mesh")
  for k in range(3):np.add.at(N,T[:,k],F)
  return T,norm(N)
 T,N=oriented(P,T)
 # Source original multi-view color atlas (nearest valid source texel only).
 atlas=raw.copy()
 for ma,b in zip((sm,fm,rm),(pr["side_crop"],pr["front_crop"],pr["rear_crop"])):
  x,y,z,w=b;m=ma[y:w,x:z];near=distance_transform_edt(~m,return_distances=False,return_indices=True);atlas[y:w,x:z]=raw[y:w,x:z][near[0],near[1]]
 Image.fromarray(atlas).save(out/"skin.jpg",quality=94,subsampling=0)
 # Axial positions from true curved tail arc; root owns head/torso, chain only
 # runs along the prehensile tail. No tail oscillation used as propulsion.
 bu=np.linspace(0,arc[-1],pr["tail_bones"]);B=np.stack([PchipInterpolator(arc,C[:,k])(bu) for k in range(3)],1)
 pos=np.vstack([np.zeros(3),world(B)])
 names=["root"]+[f"tail_{i:02d}" for i in range(len(B))];parents=[None]+[i for i in range(len(B))]
 def skin(points):
  J=[];W=[]
  for p in points:
   if p[0]<630:
    J.append([0,0,0,0]);W.append([1,0,0,0]);continue
   # Exact nearest 3D centerline point/segment separates overlapping side curls.
   a,b=C[:-1],C[1:];v=b-a;f=np.clip(np.sum((p-a)*v,axis=1)/np.sum(v*v,axis=1),0,1);q=a+v*f[:,None];k=int(np.argmin(np.sum((q-p)**2,axis=1)));u=arc[k]+(arc[k+1]-arc[k])*f[k]
   i=int(np.clip(np.searchsorted(bu,u),1,len(bu)-1));w=float(np.clip((u-bu[i-1])/(bu[i]-bu[i-1]),0,1));attach=float(np.clip((p[0]-630)/75,0,1)) if p[0]<705 else 1.
   J.append([0,i,i+1,0]);W.append([1-attach,attach*(1-w),attach*w,0])
  return np.asarray(J,np.uint8),np.asarray(W,np.float32)
 J,W=skin(V)
 # Face chart split, same positions/skin/normals preserved across seam, uses
 # side color for both flanks; front/back view texture for respective surface.
 PP=[];NN=[];UV=[];JJ=[];WW=[];TT=[];cache={}
 for tri in T:
  fn=N[tri].mean(0);chart=0 if abs(fn[0])>=abs(fn[2])*.84 else (1 if fn[2]>0 else 2)
  ids=[]
  for k in tri:
   key=(int(k),chart)
   if key not in cache:
    y,x,z=V[k];yf=pr["front_y"][0]+(y-pr["side_y"][0])*fs;yr=pr["rear_y"][0]+(y-pr["side_y"][0])*rs
    if chart==0:u,v=z,y
    elif chart==1:u,v=pr["front_axis"]+x*fs,yf
    else:u,v=pr["rear_axis"]-x*rs,yr
    cache[key]=len(PP);PP.append(P[k]);NN.append(N[k]);UV.append([np.clip(u,0,1253)/1253,np.clip(v,0,1253)/1253]);JJ.append(J[k]);WW.append(W[k])
   ids.append(cache[key])
  TT.append(ids)
 # Actual source dorsal fin as thin closed surface. Root remains embedded;
 # distal fin rays flutter independently from the tail.
 fin=np.asarray(pr["fin_outline"],float);F2=ear(fin);M=len(fin)
 Vfin=np.c_[fin[:,1],np.zeros(M),fin[:,0]];VF=np.concatenate([Vfin+[0,1.1,0],Vfin-[0,1.1,0]]);PF=world(VF);TF=[]
 for tr in F2:TF.append(tr.tolist());TF.append((tr[::-1]+M).tolist())
 for i in range(M):
  k=(i+1)%M;TF.extend([(i,i+M,k+M),(i,k+M,k)])
 TF,NF=oriented(PF,np.asarray(TF,np.uint32))
 for i,y in enumerate((465.,530.,598.)):
  p=world([y,0,523.]);pos=np.vstack([pos,p]);names.append(f"dorsal_{i}");parents.append(0)
 FJ=[];FW=[]
 for y,x,z in VF:
  i=int(np.argmin(abs(np.array([465,530,598])-y)));bone=1+len(B)+i;f=float(np.clip((z-523)/75,0,1));FJ.append([0,bone,0,0]);FW.append([1-f,f,0,0])
 g=GLB("Sea Ledger source-calibrated upright marine family");d=g.j;tex=g.tx(out/"skin.jpg","image/jpeg")
 d["materials"].append({"name":"source_skin","doubleSided":False,"pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"metallicFactor":0,"roughnessFactor":.63}})
 d["materials"].append({"name":"source_dorsal_fin","doubleSided":False,"pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"metallicFactor":0,"roughnessFactor":.55}})
 d["nodes"].append({"name":pr["key"],"children":[1]})
 for i,n in enumerate(names):d["nodes"].append({"name":n,"translation":(pos[i]-(pos[parents[i]] if parents[i] is not None else 0)).tolist()})
 for i,p in enumerate(parents):
  if p is not None:d["nodes"][p+1].setdefault("children",[]).append(i+1)
 ib=np.tile(np.eye(4),(len(pos),1,1));ib[:,3,:3]=-pos
 d["skins"].append({"joints":list(range(1,len(pos)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
 def primitive(P,N,U,J,W,T,mat):
  return {"attributes":{"POSITION":g.acc(np.asarray(P,dtype="<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(np.asarray(N,dtype="<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(np.asarray(U,dtype="<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(np.asarray(J,dtype="u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(np.asarray(W,dtype="<f4"),"VEC4",5126,34962)},"indices":g.acc(np.asarray(T,dtype="<u2").reshape(-1),"SCALAR",5123,34963),"material":mat}
 if len(PP)>65535:raise ValueError("mobile indexed mesh budget")
 d["meshes"].append({"name":sp,"primitives":[primitive(PP,NN,UV,JJ,WW,TT,0),primitive(PF,NF,np.c_[VF[:,2]/1253,VF[:,0]/1253],FJ,FW,TF,1)]});d["nodes"].append({"name":"upright_skinned_body","mesh":0,"skin":0});d["nodes"][0]["children"].append(len(d["nodes"])-1)
 clips={"Hover":(2.,12,.11,.0,True),"Swim_Up":(1.5,12,.15,.0,True),"Swim_Down":(1.5,12,.12,.0,True),"Turn_L":(1.8,12,.11,.12,False),"Turn_R":(1.8,12,.11,-.12,False),"Tail_Curl":(2.5,10,.05,.0,False),"Tail_Release":(2.5,10,.05,.0,False),"Rest":(3.,6,.035,.0,True)}
 for name,(dur,cy,amp,turn,loop) in clips.items():
  ts=np.linspace(0,dur,int(dur*36)+1,dtype=np.float32);an={"name":name,"samplers":[],"channels":[]};ti=g.acc(ts,"SCALAR",5126,mm=True)
  for i in range(len(pos)):
   vals=[]
   for t in ts/dur:
    t=float(t);t=0. if loop and t>=.999999 else t;ease=t*t*(3-2*t);env=1. if loop else math.sin(math.pi*t)**.8
    if i==0:
     a=(.035 if name=="Swim_Up" else -.035 if name=="Swim_Down" else 0.)*math.sin(2*math.pi*t)+turn*env;vals.append(quat(a,1 if turn else 0))
    elif i<=len(B):
     q=i/len(B);bend=.006*math.sin(2*math.pi*t)*q
     if name in ("Tail_Curl","Tail_Release"):bend=-.035*q*(ease if name=="Tail_Curl" else 1-ease)
     vals.append(quat(bend,0))
    else:
     j=i-len(B)-1;vals.append(quat(amp*math.sin(2*math.pi*cy*t-j*.8),1))
   ai=g.acc(np.asarray(vals,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":i,"target":{"node":i+1,"path":"rotation"}})
  d["animations"].append(an)
 model=out/(pr["key"]+"_original.glb");g.save(model);topo=body_check(model);topo.pop("file",None);topo["fullModelPrintability"]="NOT_EVALUATED"
 if not topo["closedOrientedBody"]:raise ValueError("closed source body refused")
 result={"schema":"sea-ledger-upright-marine-candidate-v1","species":sp,"lod":lod,"source_sha256":sha(ref),"glb":model.name,"glb_sha256":sha(model),"triangles":len(T)+len(TF),"joints":len(pos),"clips":list(clips),"body_topology":topo,"source_removed_tiny_component_triangles":removed,"source_tail_landmarks":len(pr["tail"]),"fin_outline_landmarks":len(fin),"physical_scale_basis":pr["scale_basis"],"status":"REVIEW_HOLD","limits":pr["limits"],"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (out/"receipt.json").write_text(json.dumps(result,indent=2)+"\n");return result
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--species",choices=SUPPORTED,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.species,a.reference,a.output,a.lod)))

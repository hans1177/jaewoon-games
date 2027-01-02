#!/usr/bin/env python3
"""Decorative jewelry exact source: masked open gold-tone relief, separate loop
band, bail, blue ornamental faceted stones and white drops. No material
composition, historical certification, arbitrary alias, or active adoption.
"""
import argparse,io,json,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from scipy.spatial import Delaunay
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from birds import compact_galliform_source as core
from fish.fish_gltf import GLB
from feather_profile import geometry,sha,blob
RUNTIME_SHA="d590512899bc212a736c3b046361c7b0ba49f681c95eaf3822677e7b81a0287a"
SOURCE_SHA="5187bd7e56865af8b95e44f6f495d27e7832b48d3ffd290bb113742fa147f12a"
PROFILE="exact_jewelry_open_relief_source_v1"
BROAD=(455,205,945,777)
FRAME=(463,334,776,638)
HEAD=(1243,541,1406,696)
def evidence(old,src,r):
 if (sha(old)!=RUNTIME_SHA or sha(src)!=SOURCE_SHA or r.get("source_sha256")!=SOURCE_SHA or r.get("source_git_blob")!=blob(src) or r.get("source_bytes")!=len(src) or r.get("target_asset_key")!="p_jewelry" or r.get("platform")!="godot" or r.get("project_original") is not True or r.get("source_origin")!="generated_original" or r.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or r.get("existing_runtime",{}).get("model_git_blob")!=blob(old) or r["existing_runtime"].get("model_bytes")!=len(old) or any(r.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","source_semantics_verified"))):raise ValueError("exact existing jewelry and separate original reference required")
def crop(a,box):
 x,y,X,Y=box;return a[y:Y,x:X]
def fgmask(a,box):
 bg=np.median(a[:50].reshape(-1,3),axis=0);im=crop(a,box)
 return np.max(abs(im.astype(float)-bg),axis=2)>19
def largest(m):
 l,k=nd.label(m);n=np.bincount(l.ravel());n[0]=0
 if not n.max():raise ValueError("empty observed jewelry outline")
 return l==n.argmax()
def source_masks(a):
 if a.shape!=(1024,1536,3):raise ValueError("exact 3-view source")
 frame=crop(a,FRAME);gold=(frame[:,:,0].astype(float)-frame[:,:,2]>24)&fgmask(a,FRAME)
 m=largest(nd.binary_closing(gold,iterations=1))
 # Existing rear shows genuine openings; never globally fill them.
 holes=nd.binary_fill_holes(m)&~m;l,k=nd.label(holes);counts=np.bincount(l.ravel());valid=[i for i,n in enumerate(counts) if i and n>=25]
 if len(valid)<5:raise ValueError("source filigree openings missing")
 xy=[(1248,643),(1251,616),(1265,587),(1300,560),(1333,544),(1363,545),(1382,552),(1397,575),(1400,600),(1391,631),(1376,656),(1347,678),(1319,692),(1287,687),(1263,669)]
 im=Image.new("1",(HEAD[2]-HEAD[0],HEAD[3]-HEAD[1]));ImageDraw.Draw(im).polygon([(x-HEAD[0],y-HEAD[1]) for x,y in xy],fill=1)
 hm=largest(nd.binary_closing(fgmask(a,HEAD)&np.asarray(im,dtype=bool),iterations=1))
 return m,hm,len(valid)
def relief(mask,rgb,box,step,transform,front,back):
 # Constrained-by-source Delaunay: actual contour samples and sparse
 # interior stations. Retain only triangles whose edge/interior samples
 # remain within the observed source signed mask. Exact boundary walls
 # follow triangle edge incidence, preserving genuine filigree apertures.
 h,w=mask.shape;sd=nd.distance_transform_edt(mask)-nd.distance_transform_edt(~mask)
 boundary=mask&~nd.binary_erosion(mask);yy,xx=np.where(boundary);B=np.c_[xx,yy];spacing=3 if step<=10 else 4
 bins={}
 for q in B:
  key=tuple(q//spacing);bins.setdefault(key,[]).append(q)
 coords=[]
 for z in bins.values():
  q=np.asarray(z);mid=q.mean(0);coords.append(q[np.argmin(np.linalg.norm(q-mid,axis=1))])
 for y in range(0,h,step):
  for x in range(0,w,step):
   if sd[y,x]>spacing:coords.append([x,y])
 V=np.unique(np.asarray(coords,float),axis=0);dt=Delaunay(V);faces=[]
 for f in dt.simplices:
  p=V[f];samples=[p.mean(0)]
  for x,y in zip(p,np.roll(p,-1,axis=0)):
   n=max(3,int(np.ceil(np.linalg.norm(y-x)/2)))
   samples.extend(np.linspace(x,y,n))
  v=np.asarray(samples);vals=nd.map_coordinates(sd,[v[:,1],v[:,0]],order=1,mode="nearest")
  if vals.min()>=-.65:faces.append(f)
 if not len(faces):raise ValueError("source relief empty")
 F=np.asarray(faces,np.int64)
 # Keep only edge-connected main source frame; discard isolated sampled
 # specks rather than producing floating decorative fragments.
 incidence={}
 for i,f in enumerate(F):
  for a,b in zip(f,np.roll(f,-1)):
   incidence.setdefault(tuple(sorted((int(a),int(b)))),[]).append(i)
 neighbors=[[] for _ in F]
 for ids in incidence.values():
  if len(ids)==2:neighbors[ids[0]].append(ids[1]);neighbors[ids[1]].append(ids[0])
 unseen=set(range(len(F)));groups=[]
 while unseen:
  a=unseen.pop();g=[a];stack=[a]
  while stack:
   b=stack.pop()
   for c in neighbors[b]:
    if c in unseen:unseen.remove(c);g.append(c);stack.append(c)
  groups.append(g)
 F=F[sorted(max(groups,key=len))]
 # A contour sampled around very narrow ornamental openings may leave two
 # triangle fans meeting only at one point. Reject the smaller fan, not fill
 # source holes or weld disjoint shells at the pinch.
 for attempt in range(20):
  E={}
  for fi,f in enumerate(F):
   for aa,bb in zip(f,np.roll(f,-1)):E.setdefault(tuple(sorted((int(aa),int(bb)))),[]).append(fi)
  boundary=[edge for edge,ids in E.items() if len(ids)==1];degree={}
  for aa,bb in boundary:degree[aa]=degree.get(aa,0)+1;degree[bb]=degree.get(bb,0)+1
  bad=[v for v,n in degree.items() if n!=2]
  if not bad:break
  drop=set()
  for v in bad:
   inc=set(np.flatnonzero(np.any(F==v,axis=1)).tolist());fans=[]
   while inc:
    a=inc.pop();g=[a];stack=[a]
    while stack:
     i=stack.pop()
     for z in F[i]:
      if z==v:continue
      for j in E[tuple(sorted((int(v),int(z))))]:
       if j in inc:inc.remove(j);g.append(j);stack.append(j)
    fans.append(g)
   if len(fans)>1:
    for g in sorted(fans,key=lambda g:(-len(g),min(g)))[1:]:drop.update(g)
  if not drop:raise ValueError("unresolved source boundary pinch")
  F=F[np.array([i not in drop for i in range(len(F))])]
 else:raise ValueError("source pinch repair exceeded bounded iterations")
 keep=np.unique(F);mapping=np.full(len(V),-1);mapping[keep]=np.arange(len(keep));V=V[keep];F=mapping[F]
 # Actual local tonal relief conservatively bounded by distance from opening.
 x,y=V.T;d=nd.map_coordinates(sd,[y,x],order=1,mode="nearest");lum=nd.map_coordinates(rgb.mean(2),[y,x],order=1,mode="nearest");relief=np.clip(d/11,0,1)*(1.2+3*np.clip((lum-75)/160,0,1))
 A=np.array([transform(q+[box[0],box[1]],front+r) for q,r in zip(V,relief)]);B=np.array([transform(q+[box[0],box[1]],back-r*.65) for q,r in zip(V,relief)])
 N=len(V);out=np.vstack((A,B));tt=[*F.tolist(),*(F[:,::-1]+N).tolist()];edges={}
 for f in F:
  for a,b in zip(f,np.roll(f,-1)):
   k=tuple(sorted((int(a),int(b))));edges.setdefault(k,[]).append((int(a),int(b)))
 for k,ls in edges.items():
  if len(ls)==1:
   a,b=ls[0];tt.extend(((a,b,b+N),(a,b+N,a+N)))
  elif len(ls)!=2:raise ValueError("nonmanifold source relief edge")
 out,T,Norm=core.closed_mesh(out,tt);U=np.vstack((V/np.array([w-1,h-1]),V/np.array([w-1,h-1])))
 return out,T,Norm,U,{"surface_vertices":N,"boundary_edges":sum(len(q)==1 for q in edges.values())}
def loop(center,a,b,R1,R2,r,width,lod):
 C=np.asarray(center);a=np.asarray(a);b=np.asarray(b);n=core.unit(np.cross(a,b));major=max(R1,R2)/r>=8;M,K=((30,8) if major else (20,6)) if lod=="pc" else ((15,6) if major else (9,5));P=[];T=[]
 for t in np.arange(M)*2*np.pi/M:
  q=C+R1*np.cos(t)*a+R2*np.sin(t)*b;tan=core.unit(-R1*np.sin(t)*a+R2*np.cos(t)*b);d=core.unit(np.cross(tan,n))
  for v in np.arange(K)*2*np.pi/K:P.append(q+r*np.cos(v)*d+width*np.sin(v)*n)
 for i in range(M):
  for j in range(K):
   k=(i+1)%M;l=(j+1)%K;a0=i*K+j;b0=i*K+l;c0=k*K+j;d0=k*K+l;T.extend(((a0,b0,d0),(a0,d0,c0)))
 return core.closed_mesh(P,T)
def flat(P,T,U):
 Q=P[T.reshape(-1)];F=np.arange(len(Q),dtype=np.uint32).reshape(-1,3);n=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]);n/=np.linalg.norm(n,axis=1)[:,None]
 return Q,F,np.repeat(n,3,axis=0),U[T.reshape(-1)]
def actual_texture(im,mask,path,size):
 near=nd.distance_transform_edt(~mask,return_distances=False,return_indices=True);Image.fromarray(im[near[0],near[1]]).resize(size,Image.Resampling.LANCZOS).save(path)
def make(old,src,r,out,lod):
 evidence(old,src,r);out.mkdir(parents=True,exist_ok=False);a=np.asarray(Image.open(io.BytesIO(src)).convert("RGB"));m,hm,hole_count=source_masks(a);P0,_,_=geometry(old);lo,hi=P0.min(0),P0.max(0);s=float(hi[1]-lo[1])/550;cx,cy,cz=[float(x) for x in (lo+hi)*.5]
 def world(q,depth):return np.array([cx+depth*s,float(lo[1])+(765-q[1])*s,cz+(700-q[0])*s])
 G=GLB("Sea Ledger exact decorative jewelry relief");parts=[];proof={}
 def mt(name,color,metal,rough):
  i=len(G.j["materials"]);G.j["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorFactor":color,"metallicFactor":metal,"roughnessFactor":rough}});return i
 def txmat(name,box,mask,metal,rough):
  p=out/(name.replace(" ","_")+".png");actual_texture(crop(a,box),mask,p,(512,512) if lod=="pc" else (256,256));i=len(G.j["materials"]);G.j["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorTexture":{"index":G.tx(p,"image/png")},"metallicFactor":metal,"roughnessFactor":rough}});return i
 gold=mt("observed decorative gold tone",[.66,.40,.13,1],.55,.42);white=mt("observed white ornamental bead",[.83,.78,.66,1],.05,.38)
 fm=txmat("source rear ornament relief",FRAME,m,.48,.45)
 P,T,N,U,info=relief(m,crop(a,FRAME),FRAME,10 if lod=="pc" else 16,world,6,-5);parts.append(("pendant_open_filigree",P,T,N,U,fm));proof["pendant_relief"]=info;proof["source_hole_count_ge25px"]=hole_count
 def add_loop(name,q,dep,ax,bx,r1,r2,r,w,mat=gold,texture_box=None):
  P,T,N=loop(world(q,dep),ax,bx,r1*s,r2*s,r*s,w*s,lod);U=None
  if texture_box:
   im=crop(a,texture_box);mask=(im[:,:,0].astype(float)-im[:,:,2]>22)&fgmask(a,texture_box);mat=txmat(name+" observed gold detail",texture_box,mask,.50,.42)
   x,y,X,Y=texture_box;sourcex=700-(P[:,2]-cz)/s;sourcey=765-(P[:,1]-float(lo[1]))/s;U=np.clip(np.c_[sourcex-x,sourcey-y]/[X-x-1,Y-y-1],0,1)
  parts.append((name,P,T,N,U,mat))
 Y=np.array([0.,1.,0.]);Z=np.array([0.,0.,1.]);X=np.array([1.,0.,0.])
 add_loop("pendant_bail_true_side_aperture",(620,273),0,X,Y,30,49,6,22,texture_box=(590,215,650,335))
 add_loop("pendant_upper_connector",(620,332),0,Z,Y,19,20,5,5)
 add_loop("pendant_blue_setting_rim",(620,489),11,Z,Y,54,72,5,4)
 # Three observed dangling link loops, and source-observed decorative drops.
 for name,q,rr in (("left",(539,590),(9,13)),("right",(697,590),(9,13)),("center",(620,647),(13,17))):
  add_loop("pendant_"+name+"_link",q,3,Z,Y,rr[0],rr[1],3.5,3.5)
 def pearl(name,x,ys,rs,dep,mat=white):
  theta=np.arange(12 if lod=="pc" else 7)*2*np.pi/(12 if lod=="pc" else 7);rings=[]
  for y,r in zip(ys,rs):
   rings.append([world([x+r*np.cos(th),y],dep+r*.85*np.sin(th)) for th in theta])
  P,T,N=core.rings_mesh(rings);parts.append((name,P,T,N,None,mat))
 for name,x,y in (("flower_top",620,395),("flower_left",539,487),("flower_right",702,486),("flower_bottom",620,590)):
  pearl(name,x,[y-11,y-7,y,y+7,y+11],[1,8,12,8,1],13)
 for name,x,y in (("left_drop",539,633),("right_drop",697,633)):
  pearl(name,x,[y-24,y-18,y-7,y+3,y+15,y+22],[2,8,17,20,15,1.5],4)
  pearl(name+"_cap",x,[y-29,y-25,y-20],[1,6,3],4,gold)
 pearl("middle_drop",620,[676,690,705,720,739,751,757],[2,12,24,29,23,12,1.7],4)
 pearl("middle_drop_cap",620,[666,675,679,683],[1,8,5,2.5],4,gold)
 def gem(name,q,rx,ry,dep,box):
  rgb=crop(a,box);mask=(rgb[:,:,2].astype(float)-rgb[:,:,0]>20)&fgmask(a,box)
  if mask.sum()<100:raise ValueError("observed blue ornamental texture missing")
  mat=txmat(name+" actual blue source",box,mask,.12,.31);K=16 if lod=="pc" else 10;angles=np.arange(K)*2*np.pi/K;rs=[];uv=[]
  for r,d,offset in ((.78,dep-4,0),(1.,dep,0),(.70,dep+11,np.pi/K),(.43,dep+16,0)):
   th=angles+offset;rs.append([world([q[0]+rx*r*np.cos(t),q[1]+ry*r*np.sin(t)],d) for t in th]);uv.extend(np.c_[.5+.48*r*np.cos(th),.5+.48*r*np.sin(th)].tolist())
  P,T,N=core.rings_mesh(rs);U=np.asarray([*uv,[.5,.5],[.5,.5]]);P,T,N,U=flat(P,T,U);parts.append((name,P,T,N,U,mat))
 gem("pendant_blue_ornamental_stone",(620,490),50,68,13,(1080,400,1220,537))
 # Actual ring aperture is an ellipse projected from a real 3D closed band.
 axis2=core.unit([.78,.63,0]);add_loop("ring_band_true_aperture",(837,680),0,Z,axis2,84,84,8,10,texture_box=(740,575,939,757))
 def ringtransform(q,d):
  dx,dy=q-[1320,615];u=.89*dx+.45*dy;v=-.45*dx+.89*dy
  return world([837+u*.60,616+v*.58],65+d)
 im=crop(a,HEAD);gm=(im[:,:,0].astype(float)-im[:,:,2]>20)&hm
 hmat=txmat("source ring front relief",HEAD,gm,.48,.45);P,T,N,U,info=relief(hm,im,HEAD,10 if lod=="pc" else 18,ringtransform,4,-5);parts.append(("ring_head_source_relief",P,T,N,U,hmat));proof["ring_relief"]=info
 add_loop("ring_blue_setting_rim",(837,616),72,Z,Y,28,35,4,3.5)
 gem("ring_blue_ornamental_stone",(837,616),25,31,74,(1283,558,1358,658))
 for i,(x,y) in enumerate(((1277,612),(1347,555),(1383,608),(1312,671))):
  dx,dy=np.array([x,y])-[1320,615];u=.89*dx+.45*dy;v=-.45*dx+.89*dy;X0=837+u*.60;Y0=616+v*.58
  pearl("ring_observed_white_bead_"+str(i+1),X0,[Y0-6,Y0-3,Y0,Y0+3,Y0+6],[1,4.5,6,4.5,1],73)
 G.j["nodes"]=[{"name":"p_jewelry","children":list(range(1,len(parts)+1))}];tris=0
 for name,P,T,N,U,mat in parts:
  at={"POSITION":G.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":G.acc(N.astype("<f4"),"VEC3",5126,34962)}
  if U is not None:at["TEXCOORD_0"]=G.acc(U.astype("<f4"),"VEC2",5126,34962)
  G.j["meshes"].append({"name":name,"primitives":[{"attributes":at,"indices":G.acc(T.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":mat}]});G.j["nodes"].append({"name":name,"mesh":len(G.j["meshes"])-1});tris+=len(T)
 if tris>(12000 if lod=="pc" else 6000):raise ValueError("bounded ornamental mesh budget "+str(tris))
 G.j.pop("skins");G.j.pop("animations");f=out/(lod+".glb");G.save(f);proof["part_names"]=[p[0] for p in parts];proof["scale_m_per_source_pixel"]=s;return f,proof
def fit(raw,src):
 P,T,_=geometry(raw);a=np.asarray(Image.open(io.BytesIO(src)).convert("RGB"));fg=fgmask(a,BROAD);ys,xs=np.where(fg);s=(ys.max()-ys.min())/(P[:,1].max()-P[:,1].min());xc=(xs.min()+xs.max())*.5;yc=(ys.min()+ys.max())*.5
 px=-(P[:,2]-(P[:,2].min()+P[:,2].max())*.5)*s+xc;py=-(P[:,1]-(P[:,1].min()+P[:,1].max())*.5)*s+yc;im=Image.new("1",(fg.shape[1],fg.shape[0]));d=ImageDraw.Draw(im)
 for tri in T:d.polygon(list(zip(px[tri],py[tri])),fill=1)
 pred=np.asarray(im);return float(np.logical_and(pred,fg).sum()/np.logical_or(pred,fg).sum())
def produce(oldp,sourcep,receiptp,out):
 old=oldp.read_bytes();src=sourcep.read_bytes();rr=receiptp.read_bytes();rec=json.loads(rr);evidence(old,src,rec);out.mkdir(parents=True,exist_ok=False);rows=[]
 for lod in ("pc","mobile"):
  f,p=make(old,src,rec,out/lod,lod);raw=f.read_bytes();P,T,_=geometry(raw);rows.append({"lod":lod,"candidate":lod+"/"+f.name,"sha256":sha(raw),"bytes":len(raw),"triangles":len(T),"fit_iou":fit(raw,src),"source_geometry":p,"actual_bounds":[P.min(0).tolist(),P.max(0).tolist()]})
 m={"schema":"sea-ledger-jewelry-relief-source-stage-v1","profile":PROFILE,"runtime_sha256":sha(old),"source_sha256":sha(src),"source_receipt_sha256":sha(rr),"legacy_broad_iou":fit(old,src),"rows":rows,"source_limit":"Source cosmetic pendant/ring, actual rear filigree openings and front-oblique decorative stones. Hidden relief, setting and depth inferred; no material/gem composition, historical provenance, physical fit, or alias change claim.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"manifest.json").write_text(json.dumps(m,indent=2)+"\n");return m
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--source",type=Path,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--receipt",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args();print(json.dumps(produce(a.source,a.reference,a.receipt,a.out)))

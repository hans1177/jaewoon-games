#!/usr/bin/env python3
"""Visual-only exact source pale angular ornamental specimen tray trade prop.
No substance composition, processing, capability or gameplay mechanics.
Existing Godot model immutable; reuse closed mesh and GLB exporter.
"""
import argparse,io,json,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from birds import compact_galliform_source as core
from fish.fish_gltf import GLB
from feather_profile import geometry,sha,blob
RUNTIME_SHA="bb2f6b86b4b1ee8cb4be48ae6db9d9366640016e783a34232a2a41786d381c4f"
SOURCE_SHA="452c0d1c22cc4752336e73dc3d68fee9cd6bdfbe5037e9c4ef0773f47d61e11e"
PROFILE="exact_visual_pale_specimen_open_tray_v1"
BOX=(435,215,925,750)
# Source frontal tip, visible rim edges, relative depth row and depth half-width
# in illustrative source pixels. Ornamental geometry only, not substance data.
SPECIMENS=[
 ("back_left",(495,332),(504,625),-44,17),
 ("back_center",(679,235),(615,747),-31,17),
 ("back_right",(864,334),(745,863),-44,17),
 ("middle_left",(605,377),(579,650),1,15),
 ("middle_right",(762,378),(711,790),1,15),
 ("front_left",(588,463),(568,651),41,16),
 ("front_right",(721,424),(665,759),41,16)
]
def evidence(old,src,r):
 if (sha(old)!=RUNTIME_SHA or sha(src)!=SOURCE_SHA or r.get("source_sha256")!=SOURCE_SHA or r.get("source_git_blob")!=blob(src) or r.get("source_bytes")!=len(src) or r.get("target_asset_key")!="nitrate" or r.get("platform")!="godot" or r.get("project_original") is not True or r.get("source_origin")!="generated_original" or r.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or r.get("existing_runtime",{}).get("model_git_blob")!=blob(old) or r["existing_runtime"].get("model_bytes")!=len(old) or any(r.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","source_semantics_verified"))):raise ValueError("exact Godot ornamental source and original required")
def source(a):
 if a.shape!=(1024,1536,3):raise ValueError("source image shape")
 x,y,X,Y=BOX;crop=a[y:Y,x:X];bg=np.median(a[:50].reshape(-1,3),axis=0)
 if bg.min()<100 or bg.max()>200:raise ValueError("source background changed")
 fg=np.max(abs(crop.astype(float)-bg),axis=2)>18;pale=(crop[:,:,2]>174)&(crop[:,:,0]>157)&fg
 if pale.sum()<10000:raise ValueError("source pale ornament mask unavailable")
 return crop,fg,pale
def rounded(depth,halfwidth,r,n,y,center):
 x0,z0=center;out=[]
 for cx,cz,start in ((depth-r,halfwidth-r,0),(-depth+r,halfwidth-r,90),(-depth+r,-halfwidth+r,180),(depth-r,-halfwidth+r,270)):
  # x=cos, z=sin; ordered perimeter around the y axis.
  for theta in np.linspace(start,start+90,n,endpoint=True)*np.pi/180:
   out.append([x0+cx+r*np.cos(theta),y,z0+cz+r*np.sin(theta)])
 return np.asarray(out)
def flat(P,T,U):
 Q=P[T.reshape(-1)];F=np.arange(len(Q),dtype=np.uint32).reshape(-1,3);v=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]);v/=np.linalg.norm(v,axis=1)[:,None]
 return Q,F,np.repeat(v,3,axis=0),U[T.reshape(-1)]
def make(old,src,r,out,lod):
 evidence(old,src,r);out.mkdir(parents=True,exist_ok=False);a=np.asarray(Image.open(io.BytesIO(src)).convert("RGB"));crop,fg,pale=source(a);P0,_,_=geometry(old);lo,hi=P0.min(0),P0.max(0);H=float(hi[1]-lo[1]);s=H/494;cx,cy,cz=(lo+hi)*.5;ybot=float(lo[1]);yr=ybot+(729-563)*s;floor=ybot+11*s;corner=(float(cx),float(cz))
 # Source side and frontal rim explicitly measured. Bottom and inside edge bevel.
 # The container is a closed wall/floor solid with a genuine open cavity.
 dims=[(74,207,5,729),(77,211,5,724),(79,222,6,577),(79,224,6,569),(76,224,6,563),(66,212,5,563),(63,205,4,575),(60,194,4,718)]
 rings=[rounded(d*s,w*s,ra*s,6 if lod=="pc" else 3,ybot+(729-y)*s,corner) for d,w,ra,y in dims]
 P,T,N=core.rings_mesh(rings)
 # Actual tan source front, edge, and inner-wall patches. UV on each authored
 # surface projected from corresponding observed source; no fabricated grain.
 size=512 if lod=="pc" else 256;atlas=Image.new("RGB",(size,size));half=size//2
 atlas.paste(Image.fromarray(a[582:720,477:886]).resize((half,half),Image.Resampling.LANCZOS),(0,0))
 atlas.paste(Image.fromarray(a[587:720,121:260]).resize((half,half),Image.Resampling.LANCZOS),(half,0))
 atlas.paste(Image.fromarray(a[545:566,474:502]).resize((half,half),Image.Resampling.LANCZOS),(0,half))
 atlas.paste(Image.fromarray(a[574:580,473:890]).resize((half,half),Image.Resampling.LANCZOS),(half,half))
 txp=out/"tray_source.png";atlas.save(txp);Q=[];Normals=[];U=[];F=[]
 K=len(rings[0])
 for tr in T:
  pp=P[tr];nn=N[tr];n=np.mean(nn,axis=0);idx=np.minimum(tr//K,len(dims)-1);inner=np.mean(idx)>=5.;rim=not inner and np.mean(idx)>=3.3
  qy=np.clip((yr-pp[:,1])/(yr-ybot),0,1)
  if inner:u=.02+.46*np.clip((pp[:,2]-cz)/(448*s)+.5,0,1);v=.52+.46*qy
  elif rim:u=.52+.46*np.clip((pp[:,2]-cz)/(448*s)+.5,0,1);v=.52+.46*np.clip((pp[:,0]-cx)/(158*s)+.5,0,1)
  elif abs(n[0])>=abs(n[2]):u=.02+.46*np.clip((pp[:,2]-cz)/(448*s)+.5,0,1);v=.02+.46*qy
  else:u=.52+.46*np.clip((pp[:,0]-cx)/(158*s)+.5,0,1);v=.02+.46*qy
  off=len(Q);Q.extend(pp);Normals.extend(nn);U.extend(np.c_[u,v]);F.append([off,off+1,off+2])
 G=GLB("Sea Ledger visual-only source open tray and pale ornaments");tex=G.tx(txp,"image/png");G.j["materials"]=[{"name":"exact source tan open display tray","pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"roughnessFactor":.84,"metallicFactor":0}}];meshes=[("source open tray wall and floor",np.asarray(Q),np.asarray(F),np.asarray(Normals),np.asarray(U),0)]
 near=distance_transform_edt(~pale,return_distances=False,return_indices=True);ip=out/"pale_source.png";Image.fromarray(crop[near[0],near[1]]).resize((768,768) if lod=="pc" else (384,384),Image.Resampling.LANCZOS).save(ip);it=G.tx(ip,"image/png");G.j["materials"].append({"name":"observed generic pale angular ornamental surface","pbrMetallicRoughness":{"baseColorTexture":{"index":it},"roughnessFactor":.63,"metallicFactor":0}})
 rows=[];bx,by,BX,BY=BOX;rrim=563
 def world(x,y,d):return np.array([cx+d*s,ybot+(729-y)*s,cz+(680-x)*s])
 for name,(xt,yt),(xl,xr),dep,depth in SPECIMENS:
  mid=(xl+xr)*.5;wide=(xr-xl)*.5
  # Closed facets with hidden taper below source rim. The apex and rim silhouette
  # are observed; below-rim geometry is explicitly inferred.
  corners=np.array([[1,0],[0,1],[-1,0],[0,-1]],float)
  if lod=="pc":
   corners=np.array([[.98,.06],[.06,.98],[-.06,.98],[-.98,.06],[-.98,-.06],[-.06,-.98],[.06,-.98],[.98,-.06]])
  # ring coordinates: z broad direction, x depth.
  outline=[(mid,718,wide*.64,depth*.82),(mid,603,wide*.82,depth),(mid,rrim,wide,depth),(xt+(mid-xt)*.36,yt+(rrim-yt)*.36,wide*.36,depth*.36),(xt,yt+1,max(.85,wide*.015),max(.7,depth*.02))]
  rings=[]
  for x,y,w,d in outline:rings.append(np.asarray([world(x+q[0]*w,y,dep+q[1]*d) for q in corners]))
  P,T,N=core.rings_mesh(rings);sourcex=680-(P[:,2]-cz)/s;sourcey=729-(P[:,1]-ybot)/s;UV=np.clip(np.c_[sourcex-bx,sourcey-by]/[BX-bx-1,BY-by-1],0,1);P,T,N,UV=flat(P,T,UV)
  meshes.append((name,P,T,N,UV,1));rows.append({"name":name,"source_tip":[xt,yt],"source_rim_edges":[xl,xr],"inferred_depth_row":dep,"floor_min_y":float(P[:,1].min())})
 G.j["nodes"]=[{"name":"nitrate","children":list(range(1,len(meshes)+1))}];tris=0
 for name,P,T,N,U,mat in meshes:
  at={"POSITION":G.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":G.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":G.acc(U.astype("<f4"),"VEC2",5126,34962)}
  G.j["meshes"].append({"name":name,"primitives":[{"attributes":at,"indices":G.acc(T.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":mat}]});G.j["nodes"].append({"name":name,"mesh":len(G.j["meshes"])-1});tris+=len(T)
 if tris>3000:raise ValueError("ornamental mobile budget")
 G.j.pop("skins");G.j.pop("animations");f=out/(lod+".glb");G.save(f)
 return f,rows,{"floor_y":floor,"rim_y":yr,"center_xz":[float(cx),float(cz)],"inner_floor_half_extent_xz":[60*s,194*s],"source_tray_front_width_px":448,"source_edge_width_px":158}
def fit(raw,src):
 P,T,_=geometry(raw);_,fg,_=source(np.asarray(Image.open(io.BytesIO(src)).convert("RGB")));x,y,X,Y=BOX;ys,xs=np.where(fg);s=(ys.max()-ys.min())/(P[:,1].max()-P[:,1].min());xc=(xs.min()+xs.max())*.5;yc=(ys.min()+ys.max())*.5
 px=-(P[:,2]-(P[:,2].min()+P[:,2].max())*.5)*s+xc;py=-(P[:,1]-(P[:,1].min()+P[:,1].max())*.5)*s+yc;im=Image.new("1",(X-x,Y-y));d=ImageDraw.Draw(im)
 for tri in T:d.polygon(list(zip(px[tri],py[tri])),fill=1)
 pred=np.asarray(im);return float(np.logical_and(pred,fg).sum()/np.logical_or(pred,fg).sum())
def edge_fit(raw,src):
 P,T,_=geometry(raw);a=np.asarray(Image.open(io.BytesIO(src)).convert("RGB"),float);bg=np.median(a[:50].reshape(-1,3),axis=0);crop=a[220:750,95:285];fg=np.max(abs(crop-bg),axis=2)>18;ys,xs=np.where(fg);s=(ys.max()-ys.min())/(P[:,1].max()-P[:,1].min());xc=(xs.min()+xs.max())*.5;yc=(ys.min()+ys.max())*.5;px=-(P[:,0]-(P[:,0].min()+P[:,0].max())*.5)*s+xc;py=-(P[:,1]-(P[:,1].min()+P[:,1].max())*.5)*s+yc;im=Image.new("1",(fg.shape[1],fg.shape[0]));d=ImageDraw.Draw(im)
 for tri in T:d.polygon(list(zip(px[tri],py[tri])),fill=1)
 pred=np.asarray(im)
 return {"edge_iou":float(np.logical_and(pred,fg).sum()/np.logical_or(pred,fg).sum()),"depth_height_ratio":float((P[:,0].max()-P[:,0].min())/(P[:,1].max()-P[:,1].min())),"source_edge_ratio":float((xs.max()-xs.min())/(ys.max()-ys.min()))}
def produce(oldp,sourcep,receiptp,out):
 old=oldp.read_bytes();src=sourcep.read_bytes();rr=receiptp.read_bytes();rec=json.loads(rr);evidence(old,src,rec);out.mkdir(parents=True,exist_ok=False);rows=[]
 for lod in ("pc","mobile"):
  f,r,box=make(old,src,rec,out/lod,lod);raw=f.read_bytes();P,T,_=geometry(raw);rows.append({"lod":lod,"candidate":lod+"/"+f.name,"sha256":sha(raw),"bytes":len(raw),"triangles":len(T),"fit_iou":fit(raw,src),"edge_fit":edge_fit(raw,src),"ornaments":r,"open_tray":box,"actual_bounds":[P.min(0).tolist(),P.max(0).tolist()]})
 m={"schema":"sea-ledger-specimen-tray-source-stage-v1","profile":PROFILE,"runtime_sha256":sha(old),"source_sha256":sha(src),"source_receipt_sha256":sha(rr),"legacy_broad_iou":fit(old,src),"legacy_edge_fit":edge_fit(old,src),"rows":rows,"source_limit":"Visual-only stylized seven pale angular ornaments in open tan display tray. Source front and side dimensions trace existing asset image; oblique placement and hidden bases inferred. No substance composition, manufacturing, chemical process, functional or gameplay claim.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"manifest.json").write_text(json.dumps(m,indent=2)+"\n");return m
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--source",type=Path,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--receipt",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args();print(json.dumps(produce(a.source,a.reference,a.receipt,a.out)))

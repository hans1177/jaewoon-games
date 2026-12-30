#!/usr/bin/env python3
"""Existing original vanilla bundle, six visible pods and actual source rope.
Reuse deterministic closed loft/GLB and exact original identity; no live change.
"""
import argparse,json,io,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt,gaussian_filter1d,binary_closing
from scipy.optimize import linear_sum_assignment
from scipy.spatial import ConvexHull
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from birds import compact_galliform_source as core
from fish.fish_gltf import GLB
from feather_profile import geometry,sha,blob
RUNTIME_SHA="e5fb847dbde781525a17a9d7e7ec6fd32a5c5db38472be460b06f2f4b574d3b8"
SOURCE_SHA="de1c97a401e2ef2cac0954b9d5a0ce5eb18386a6370b37661e36ee83ebbadf57"
PROFILE="exact_six_pod_bound_vanilla_source_v1"
BOX=(280,325,910,685)
# Representative visible broad source branches: x, center y, half width in px.
PODS=[
 [[303,514,2],[350,481,9],[430,444,15],[520,415,17],[600,398,15],[700,380,11],[800,365,9],[861,355,5],[872,348,2]],
 [[306,514,2],[350,497,8],[430,472,12],[520,454,14],[600,447,12],[700,435,10],[800,428,8],[870,429,4],[881,424,2]],
 [[308,514,2],[350,506,7],[430,495,12],[520,489,14],[600,489,14],[700,488,13],[800,490,10],[876,494,5],[888,498,2]],
 [[310,515,2],[350,519,7],[430,522,10],[520,527,13],[600,535,15],[700,544,13],[800,555,9],[871,565,4],[885,560,2]],
 [[311,517,2],[350,530,8],[430,547,11],[520,561,13],[600,573,14],[700,592,12],[800,610,9],[860,625,4],[874,625,2]],
 [[314,520,2],[350,540,9],[430,567,14],[520,588,17],[600,612,15],[700,634,11],[800,652,8],[851,661,4],[863,656,2]]
]
def evidence(old,source,rec):
 if sha(old)!=RUNTIME_SHA or sha(source)!=SOURCE_SHA or rec.get("source_sha256")!=SOURCE_SHA or rec.get("source_git_blob")!=blob(source) or rec.get("source_bytes")!=len(source) or rec.get("target_asset_key")!="vanilla" or rec.get("platform")!="godot" or rec.get("project_original") is not True or rec.get("source_origin")!="generated_original" or rec.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or rec.get("existing_runtime",{}).get("model_git_blob")!=blob(old) or rec["existing_runtime"].get("model_bytes")!=len(old) or any(rec.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","source_semantics_verified")):raise ValueError("exact original and separate generated supplement required")
def source_masks(a):
 if a.shape!=(1024,1536,3):raise ValueError("source image layout")
 x,y,X,Y=BOX;crop=a[y:Y,x:X];bg=np.median(a[:50].reshape(-1,3),axis=0)
 if bg.min()<100 or bg.max()>200:raise ValueError("source neutral background")
 fg=np.max(abs(crop.astype(float)-bg),axis=2)>19;lum=crop.mean(2);dark=(lum<110)&fg;rope=(crop[:,:,0]>160)&((crop[:,:,0].astype(float)-crop[:,:,2])>20)&fg
 return crop,dark,rope,fg
def axes(dark):
 # Source masks correct coarse visible branch paths. In overlapping root
 # use exact outer envelope and preserve explicitly inferred interior order.
 base=[]
 for rows in PODS:
  a=np.asarray(rows,float);base.append((a[0,0],a[-1,0],PchipInterpolator(a[:,0],a[:,1]),PchipInterpolator(a[:,0],a[:,2])))
 X=np.arange(303,889,dtype=float);Y=np.full((6,len(X)),np.nan);R=Y.copy();bx,by,_,_=BOX
 for k,x in enumerate(X):
  active=[i for i,(a,b,_,_) in enumerate(base) if a<=x<=b];pred=np.array([float(base[i][2](x)) for i in active]);pr=np.array([float(base[i][3](x)) for i in active]);yy=np.flatnonzero(binary_closing(dark[:,int(x-bx)],iterations=2))+by
  if not len(active):continue
  if len(yy)>2 and x<548:
   pl=min(pred-pr);ph=max(pred+pr);tl,th=np.quantile(yy,[.01,.99]);factor=(th-tl)/max(1.,ph-pl);pred=tl+(pred-pl)*factor;pr=np.maximum(1.2,pr*factor)
  if x>=597 and len(yy)>2:
   rr=np.split(yy,np.where(np.diff(yy)>3)[0]+1);rr=[q for q in rr if len(q)>=3]
   centers=np.array([q.mean() for q in rr]);width=np.array([(q[-1]-q[0]+1)*.5 for q in rr])
   if len(rr):
    I,J=linear_sum_assignment(abs(pred[:,None]-centers[None,:]))
    for i,j in zip(I,J):
     if abs(pred[i]-centers[j])<22 and width[j]<26:
      pred[i]=centers[j];pr[i]=max(1.2,width[j])
  for i,y,r in zip(active,pred,pr):Y[i,k]=y;R[i,k]=r
 curves=[]
 for i,(a,b,_,_) in enumerate(base):
  ix=np.flatnonzero(np.isfinite(Y[i]));xx=X[ix];yc=gaussian_filter1d(Y[i,ix],2.0);rc=np.maximum(1.2,gaussian_filter1d(R[i,ix],1.8));curves.append((a,b,PchipInterpolator(xx,yc),PchipInterpolator(xx,rc)))
 return curves
def packed_depth(curves):
 # Fit hidden pod order without forcing coincident broad-image stems into
 # intersecting geometry. Conservative elliptical cross-sections in source px.
 X=np.arange(300,893,dtype=float);D=np.zeros((6,len(X)))
 for n,x in enumerate(X):
  active=[i for i,(a,b,_,_) in enumerate(curves) if a<=x<=b]
  if not active:continue
  centers={i:float(curves[i][2](x)) for i in active};r={i:float(curves[i][3](x)) for i in active}
  pos={}
  for i in active:
   req=[0.]
   for j in pos:
    dy=abs(centers[i]-centers[j]);s=r[i]+r[j]
    if dy<s:
     need=.58*s*np.sqrt(max(0,1-(dy/s)**2))+4.5
    else:need=0
    baseline=8.*np.sqrt(max(0,np.sin(np.pi*np.clip((x-300)/593,0,1))))*(i-j)
    req.append(pos[j]+max(need,baseline))
   pos[i]=max(req)
  mid=(min(pos[i]-.58*r[i] for i in pos)+max(pos[i]+.58*r[i] for i in pos))*.5
  for i in active:D[i,n]=pos[i]-mid
 # Only interpolate valid individual path ranges.
 for i,(a,b,_,_) in enumerate(curves):
  ids=np.flatnonzero((X>=a)&(X<=b));D[i]=np.interp(X,X[ids],D[i,ids]);D[i]=gaussian_filter1d(D[i],1.2)
 D[5]+=2.5*np.exp(-((X-549.)/36.)**2)
 return X,D
def material_texture(crop,mask,path,size):
 near=distance_transform_edt(~mask,return_distances=False,return_indices=True);im=Image.fromarray(crop[near[0],near[1]]).resize(size,Image.Resampling.LANCZOS);im.save(path)
def make(old,src,rec,out,lod):
 evidence(old,src,rec);out.mkdir(parents=True,exist_ok=False);a=np.asarray(Image.open(io.BytesIO(src)).convert("RGB"));crop,dark,rope,fg=source_masks(a)
 P0,_,_=geometry(old);lo,hi=P0.min(0),P0.max(0);L=float(hi[2]-lo[2]);scale=L/585;center=(lo+hi)*.5
 curves=axes(dark);X,D=packed_depth(curves)
 # world front +X looks right along -Z; preserve existing broad orientation.
 def point(x,y,depth):return np.array([center[0]+depth*scale,center[1]+(505-y)*scale,center[2]-(x-595)*scale])
 def cross(i,x,theta):
  _,_,f,g=curves[i];y=float(f(x));r=max(1.2,float(g(x)));v=core.unit([-float(f.derivative()(x)),1.]);b=np.array([x,y])+r*np.cos(theta)[:,None]*v;d=float(np.interp(x,X,D[i]))
  # Mild longitudinal source-observed wrinkle relief; not scanning thickness.
  shape=1+.036*np.cos(theta*5+i*.37)+.016*np.cos(theta*9+x*.018);q=[]
  for j,p in enumerate(b):
   pp=point(p[0],p[1],d+.58*r*np.sin(theta[j])*shape[j]);q.append(pp)
  return np.asarray(q),b
 G=GLB("Sea Ledger existing vanilla exact source bundle");meshes=[];rows=[]
 podtex=out/"pod_source.png";material_texture(crop,dark,podtex,(1024,512) if lod=="pc" else (512,256));tex=G.tx(podtex,"image/png")
 G.j["materials"]=[{"name":"six source vanilla pods, dark dried skin","pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"roughnessFactor":.86,"metallicFactor":0}}]
 N,K=(36,14) if lod=="pc" else (20,8);theta=np.arange(K)*2*np.pi/K;bx,by,BX,BY=BOX
 for i,(xa,xb,_,_) in enumerate(curves):
  rings=[];uv=[]
  for x in np.linspace(xa,xb,N):
   Q,B=cross(i,x,theta);rings.append(Q);uv.extend(((B-[bx,by])/[BX-bx-1,BY-by-1]).tolist())
  P,T,Norm=core.rings_mesh(rings);uv=np.asarray([*uv,np.mean(uv[:K],0),np.mean(uv[-K:],0)]);meshes.append((f"source pod {i+1}",P,T,Norm,uv,0));rows.append({"pod":i+1,"source_stations":PODS[i],"length_m":(xb-xa)*scale})
 # Encircling rope: convex cross-section support from actual pod rings (source x 576).
 # Curved source broad rope, local wrapped support at this station.
 rope_x=576.;cloud=np.vstack([cross(i,rope_x,np.arange(64)*2*np.pi/64)[0][:,:2] for i in range(6)]);hull=ConvexHull(cloud);C=(cloud.min(0)+cloud.max(0))*.5
 M,Q=(96,12) if lod=="pc" else (44,8);phi=np.arange(M)*2*np.pi/M;rr=.0115;rads=[];centers=[];rope_stations=[]
 for f in phi:
  station=566.+15.*np.cos(f)**2+5.*np.sin(f);rope_stations.append(station)
  actual=np.vstack([cross(i,station,np.arange(64)*2*np.pi/64)[0][:,:2] for i in range(6)]);hh=ConvexHull(actual);cc=(actual.min(0)+actual.max(0))*.5;centers.append(cc)
  d=np.array([np.cos(f),np.sin(f)]);den=hh.equations[:,:2]@d;num=-(hh.equations[:,:2]@cc+hh.equations[:,2]);rads.append(float(np.min(num[den>1e-9]/den[den>1e-9])))
 rads=np.asarray(rads);smooth=gaussian_filter1d(rads,.8,mode="wrap");rads=np.maximum(smooth,rads-.001)+rr*.92+.0035
 path=[]
 for f,r,cc,station in zip(phi,rads,centers,rope_stations):
  q=cc+r*np.array([np.cos(f),np.sin(f)]);path.append([q[0],q[1],point(station,505,0)[2]])
 path=np.asarray(path);P=[];UV=[];T=[]
 for i,f in enumerate(phi):
  d=core.unit(path[(i+1)%M]-path[(i-1)%M]);u=core.unit(np.cross(d,[0.,0.,1.]));v=core.unit(np.cross(d,u))
  for j,th in enumerate(np.arange(Q)*2*np.pi/Q):
   rad=rr*(1+.10*np.cos(3*th-12*f));P.append(path[i]+rad*(np.cos(th)*u+np.sin(th)*v))
   # Actual source rope texture from broad tan rope pixels; along loop UV repeats only source crop.
   UV.append([.45+.10*np.cos(th),.16+.68*(1+np.sin(f))*.5])
 for i in range(M):
  ni=(i+1)%M
  for j in range(Q):
   nj=(j+1)%Q;a0=i*Q+j;b0=i*Q+nj;c0=ni*Q+j;d0=ni*Q+nj;T.extend(((a0,b0,d0),(a0,d0,c0)))
 P,T,Norm=core.closed_mesh(P,T);ropepath=out/"rope_source.png";material_texture(crop,rope,ropepath,(768,512) if lod=="pc" else (384,256));rt=G.tx(ropepath,"image/png");G.j["materials"].append({"name":"observed tan wrapped fiber rope","pbrMetallicRoughness":{"baseColorTexture":{"index":rt},"roughnessFactor":.92,"metallicFactor":0}});meshes.append(("source bound rope",P,T,Norm,np.asarray(UV),1))
 G.j["nodes"]=[{"name":"vanilla","children":list(range(1,len(meshes)+1))}];tris=0
 for name,P,T,N,U,mat in meshes:
  at={"POSITION":G.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":G.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":G.acc(U.astype("<f4"),"VEC2",5126,34962)}
  G.j["meshes"].append({"name":name,"primitives":[{"attributes":at,"indices":G.acc(T.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":mat}]});G.j["nodes"].append({"name":name,"mesh":len(G.j["meshes"])-1});tris+=len(T)
 if tris>(9000 if lod=="pc" else 3500):raise ValueError("mobile budget")
 G.j.pop("skins");G.j.pop("animations");f=out/(lod+".glb");G.save(f)
 return f,rows,{"source_rope_station_x":rope_x,"rope_centerline_points":M,"rope_radius_m":rr,"measured_pod_hull_width_m":float(np.ptp(cloud[:,0])),"measured_pod_hull_height_m":float(np.ptp(cloud[:,1])),"intended_bound_contact":True,"rope_support_each_actual_station":True}
def fit(raw,source):
 P,T,_=geometry(raw);crop,_,_,fg=source_masks(np.asarray(Image.open(io.BytesIO(source)).convert("RGB")));x,y,X,Y=BOX;ys,xs=np.where(fg);s=(xs.max()-xs.min())/(P[:,2].max()-P[:,2].min());xc=(xs.min()+xs.max())*.5;yc=(ys.min()+ys.max())*.5
 px=-(P[:,2]-(P[:,2].min()+P[:,2].max())*.5)*s+xc;py=-(P[:,1]-(P[:,1].min()+P[:,1].max())*.5)*s+yc;im=Image.new("1",(X-x,Y-y));d=ImageDraw.Draw(im)
 for tri in T:d.polygon(list(zip(px[tri],py[tri])),fill=1)
 pred=np.asarray(im);return float(np.logical_and(pred,fg).sum()/np.logical_or(pred,fg).sum())
def produce(oldp,sourcep,receiptp,out):
 old=oldp.read_bytes();src=sourcep.read_bytes();rr=receiptp.read_bytes();rec=json.loads(rr);evidence(old,src,rec);out.mkdir(parents=True,exist_ok=False);rows=[]
 for lod in ("pc","mobile"):
  f,q,r=make(old,src,rec,out/lod,lod);raw=f.read_bytes();P,T,_=geometry(raw);rows.append({"lod":lod,"candidate":lod+"/"+f.name,"sha256":sha(raw),"bytes":len(raw),"triangles":len(T),"fit_iou":fit(raw,src),"pod_measurements":q,"rope_geometry":r,"actual_bounds":[P.min(0).tolist(),P.max(0).tolist()]})
 m={"schema":"sea-ledger-vanilla-bundle-source-stage-v1","profile":PROFILE,"runtime_sha256":sha(old),"source_sha256":sha(src),"source_receipt_sha256":sha(rr),"legacy_broad_iou":fit(old,src),"rows":rows,"source_limit":"Six source-visible fanned pods, actual source dark skin and tan rope. Hidden individual depth packing and subtle skin ridge relief inferred within source edge silhouette; rope follows actual candidate bundle cross-section, not a scan. No decorative flower or new slot.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"manifest.json").write_text(json.dumps(m,indent=2)+"\n");return m
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--source",type=Path,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--receipt",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args();print(json.dumps(produce(a.source,a.reference,a.receipt,a.out)))

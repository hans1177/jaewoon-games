#!/usr/bin/env python3
"""Exact source-backed paired feather trade good; reuse existing GLB/closed loft.
Original current Godot model stays immutable. No live adoption or generic plate.
"""
import argparse,hashlib,json,io,struct,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,gaussian_filter1d
from scipy.interpolate import PchipInterpolator
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from birds import compact_galliform_source as core
from fish.fish_gltf import GLB
RUNTIME_SHA="9ba4331185a36ce92d7e20e53ecd394038d357db9f555d5d814101cd9699fc2e"
SOURCE_SHA="eceb19ad686bf3ecda6a37927a5af180dcc0594a3999b881cbcff01c4ed87a6a"
PROFILE="exact_crossed_feather_vane_source_v1"
BROAD_BOX=(380,95,890,867)
PROFILES={
 "charcoal":{"shaft":[[451,124],[483,234],[524,372],[572,535],[611,670],[660,846]],"vane_end":742,"edge_x":[221,209,199,190,180,176],"radius":[1.3,2.1,3.2,3.8,4.3,5.5]},
 "cream":{"shaft":[[827,119],[791,240],[746,385],[700,525],[659,666],[603,846]],"vane_end":738,"edge_x":[184,166,157,158,170,193],"radius":[1.3,2.1,3.0,3.6,4.5,5.8]}
}
def sha(raw):return hashlib.sha256(raw).hexdigest()
def blob(raw):return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
def geometry(raw):
 n=struct.unpack_from("<I",raw,12)[0];j=json.loads(raw[20:20+n]);b=raw[28+n:]
 def read(i,dt,k):
  a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]];return np.frombuffer(b,dt,count=a["count"]*k,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
 P=[];T=[];base=0
 for mesh in j["meshes"]:
  for p in mesh["primitives"]:
   pp=read(p["attributes"]["POSITION"],"<f4",3);ii=p["indices"];tt=read(ii,{5123:"<u2",5125:"<u4"}[j["accessors"][ii]["componentType"]],1).reshape(-1,3);P.append(pp);T.append(tt+base);base+=len(pp)
 return np.concatenate(P),np.concatenate(T),j
def evidence(old,source,rec):
 if sha(old)!=RUNTIME_SHA or sha(source)!=SOURCE_SHA or rec.get("source_sha256")!=SOURCE_SHA or rec.get("source_git_blob")!=blob(source) or rec.get("source_bytes")!=len(source) or rec.get("target_asset_key")!="feathers" or rec.get("platform")!="godot" or rec.get("project_original") is not True or rec.get("source_origin")!="generated_original" or rec.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or rec.get("existing_runtime",{}).get("model_git_blob")!=blob(old) or rec["existing_runtime"].get("model_bytes")!=len(old) or any(rec.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","source_semantics_verified")):raise ValueError("exact existing feather and separate generated supplement required")
def masks(a):
 if a.shape!=(1024,1536,3):raise ValueError("exact source image layout")
 x,y,X,Y=BROAD_BOX;crop=a[y:Y,x:X];lum=crop.mean(2);bg=np.median(a[:50].reshape(-1,3),axis=0)
 if not np.array_equal(bg,[178,171,167]):raise ValueError("source neutral ground changed")
 fg=np.max(abs(crop.astype(float)-bg),axis=2)>15
 dark=(lum<145)&fg;light=(crop[:,:,0]>184)&((crop[:,:,0].astype(float)-crop[:,:,2])>19)&fg
 return crop,dark,light,fg
def sample_mask(m,center,perp,lim=160):
 x,y,_,_=BROAD_BOX;u=np.arange(-lim,lim+1,.5);p=np.asarray(center)+u[:,None]*perp;xx=np.rint(p[:,0]-x).astype(int);yy=np.rint(p[:,1]-y).astype(int);good=(xx>=0)&(xx<m.shape[1])&(yy>=0)&(yy<m.shape[0]);v=np.zeros(len(u),bool);v[good]=m[yy[good],xx[good]]
 hit=u[v];return (float(np.quantile(hit,.02)),float(np.quantile(hit,.98))) if len(hit)>5 else (np.nan,np.nan)
def separation_mm(name,y):
 # Source broad overlap must not be fused. Exact side view has differing poses;
 # bound a local occluded quill order correction near observed crossed bases.
 if name!="cream":return 0.
 return float(np.interp(y,[650,690,715,745,765,790,820,846],[0,0,-8,-22,-23,-15,0,0]))
def maker(old,source,rec,out,lod):
 evidence(old,source,rec);out.mkdir(parents=True,exist_ok=False);a=np.asarray(Image.open(io.BytesIO(source)).convert("RGB"));crop,dark,light,fg=masks(a);P0,T0,_=geometry(old);low,high=P0.min(0),P0.max(0);H=float(high[1]-low[1]);scale=H/(846-119);centerx=float((low[0]+high[0])*.5)
 def world(xy,depth,name):return np.array([centerx+(depth-183)*H/(896-93)+.001*separation_mm(name,xy[1]),float(low[1])+(846-xy[1])*scale,(xy[0]-637)*scale])
 G=GLB("Sea Ledger existing source feather vane profile");parts=[];report=[];allgeom=[]
 for name,m in zip(PROFILES,(dark,light)):
  p=PROFILES[name];xy=np.asarray(p["shaft"],float);ys=xy[:,1];spline=PchipInterpolator(ys,xy[:,0]);edge=PchipInterpolator(ys,p["edge_x"]);rad=PchipInterpolator(ys,p["radius"])
  N,K=(70,20) if lod=="pc" else (36,12);rows=np.linspace(ys[0],p["vane_end"],N);data=[]
  for yy in rows:
   xx=float(spline(yy));dr=float(spline.derivative()(yy));perp=core.unit([1.,-dr]);l,r=sample_mask(m,[xx,yy],perp);data.append((l,r))
  vals=np.asarray(data);clean=np.all(np.isfinite(vals),axis=1)
  if clean.sum()<.86*N:raise ValueError("incomplete observed vane silhouette")
  vals=np.column_stack([gaussian_filter1d(np.interp(rows,rows[clean],vals[clean,i]),.75) for i in range(2)])
  # Source overlapping bases are intentionally separate; taper narrow ends and
  # preserve asymmetric measured outline. Thin edge is not source projection thickness.
  vals[0]*=.45;vals[-1]*=.35;angles=np.arange(K)*2*np.pi/K;rings=[];px=[]
  for i,(yy,(l,r)) in enumerate(zip(rows,vals)):
   xx=float(spline(yy));dr=float(spline.derivative()(yy));perp=core.unit([1.,-dr]);mid=(l+r)*.5;half=max(1.,(r-l)*.5);off=mid+half*np.cos(angles)
   pts=np.array([xx,yy])+off[:,None]*perp
   thickness=.00065+.0007*np.sin(np.pi*i/(N-1));depth=float(edge(yy))
   ring=[]
   for j,q in enumerate(pts):
    wp=world(q,depth,name);wp[0]+=thickness*np.sin(angles[j])+.0018*(np.cos(angles[j])**2);ring.append(wp)
   rings.append(ring);px.extend(pts.tolist())
  P,T,Norm=core.rings_mesh(rings);px=np.asarray([*px,np.mean(px[:K],axis=0),np.mean(px[-K:],axis=0)])
  x,y,X,Y=BROAD_BOX;UV=(px-[x,y])/[X-x-1,Y-y-1]
  # Actual source color for each observed feather; nearest own-color pixels
  # avoid background and opposite feather bleeding across the occluded edge.
  nn=distance_transform_edt(~m,return_distances=False,return_indices=True);im=Image.fromarray(crop[nn[0],nn[1]]).resize((768,1024) if lod=="pc" else (384,512),Image.Resampling.LANCZOS);texpath=out/(name+"_vane.png");im.save(texpath)
  ti=G.tx(texpath,"image/png");mat=len(G.j["materials"]);G.j["materials"].append({"name":name+" exact source vane","pbrMetallicRoughness":{"baseColorTexture":{"index":ti},"roughnessFactor":.82,"metallicFactor":0}})
  parts.append((name+"_vane",P,T,Norm,UV,mat));allgeom.append((P,T));report.append({"name":name,"valid_measured_rows":int(clean.sum()),"rows":N,"vane_source_width_max_px":float(np.max(vals[:,1]-vals[:,0])),"source_shape":"broad reverse, edge view depth","local_hidden_crossing_offset_mm":23 if name=="cream" else 0})
  # Continuous source shaft, exact spline and measured representative radius.
  R=40 if lod=="pc" else 25;K2=12 if lod=="pc" else 8;q=np.linspace(ys[0],ys[-1],R);ang=np.arange(K2)*2*np.pi/K2;rs=[]
  for yy in q:
   x=float(spline(yy));zprime=float(spline.derivative()(yy));direction=core.unit([0.,-1.,zprime]);u=core.unit(np.cross(direction,[1,0,0]));v=core.unit(np.cross(direction,u));c=world([x,yy],float(edge(yy)),name);c[0]+=.0019;rr=float(rad(yy))*scale
   rs.append(c+rr*(np.cos(ang)[:,None]*u+np.sin(ang)[:,None]*v))
  P,T,Norm=core.rings_mesh(rs);mat=len(G.j["materials"]);G.j["materials"].append({"name":name+" source quill","pbrMetallicRoughness":{"baseColorFactor":([.43,.32,.17,1] if name=="charcoal" else [.57,.43,.24,1]),"roughnessFactor":.75,"metallicFactor":0}})
  parts.append((name+"_quill",P,T,Norm,None,mat));allgeom.append((P,T))
 G.j["nodes"]=[{"name":"feathers","children":list(range(1,len(parts)+1))}];tris=0
 for name,P,T,N,UV,mat in parts:
  att={"POSITION":G.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":G.acc(N.astype("<f4"),"VEC3",5126,34962)}
  if UV is not None:att["TEXCOORD_0"]=G.acc(UV.astype("<f4"),"VEC2",5126,34962)
  G.j["meshes"].append({"name":name,"primitives":[{"attributes":att,"indices":G.acc(T.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":mat}]});G.j["nodes"].append({"name":name,"mesh":len(G.j["meshes"])-1});tris+=len(T)
 if tris>(9000 if lod=="pc" else 3500):raise ValueError("existing mobile budget")
 G.j.pop("skins");G.j.pop("animations");file=out/(lod+".glb");G.save(file);return file,report
def fit(raw,source,normalize=True):
 P,T,j=geometry(raw);a=np.asarray(Image.open(io.BytesIO(source)).convert("RGB"));crop,_,_,fg=masks(a);x,y,X,Y=BROAD_BOX
 # Compare exact broad silhouette, preserving old aspect ratio and centering,
 # not forcing legacy to a mismatched new image width. Source reverse view.
 # Exclude tiny anti-aliased noise in uniform source background.
 ys,xs=np.where(fg);h=float(ys.max()-ys.min());xc=(xs.min()+xs.max())*.5;yc=(ys.min()+ys.max())*.5
 s=h/(P[:,1].max()-P[:,1].min());px=(P[:,2]-(P[:,2].min()+P[:,2].max())*.5)*s+xc;py=-(P[:,1]-(P[:,1].min()+P[:,1].max())*.5)*s+yc
 im=Image.new("1",(X-x,Y-y));d=ImageDraw.Draw(im)
 for tri in T:d.polygon(list(zip(px[tri],py[tri])),fill=1)
 pred=np.asarray(im);return float(np.logical_and(pred,fg).sum()/np.logical_or(pred,fg).sum())
def produce(oldp,sourcep,receiptp,out):
 old=Path(oldp).read_bytes();src=Path(sourcep).read_bytes();rr=Path(receiptp).read_bytes();r=json.loads(rr);evidence(old,src,r);out.mkdir(parents=True,exist_ok=False);rows=[]
 for lod in ("pc","mobile"):
  f,q=maker(old,src,r,out/lod,lod);raw=f.read_bytes();P,T,_=geometry(raw);rows.append({"lod":lod,"candidate":lod+"/"+f.name,"sha256":sha(raw),"bytes":len(raw),"triangles":len(T),"fit_iou":fit(raw,src),"vane_measurements":q,"actual_bounds":[P.min(0).tolist(),P.max(0).tolist()]})
 obs={"schema":"sea-ledger-feather-source-stage-v1","profile":PROFILE,"runtime_sha256":sha(old),"source_sha256":sha(src),"source_receipt_sha256":sha(rr),"legacy_broad_iou":fit(old,src),"rows":rows,"source_limit":"Two observed feather vanes and shafts. Source broad reverse and edge projection are not a scanner; depth curvature, hidden barb overlap and material back inferred. No native appearance or active replacement approval.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"manifest.json").write_text(json.dumps(obs,indent=2)+"\n");return obs
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--source",type=Path,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--receipt",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args();print(json.dumps(produce(a.source,a.reference,a.receipt,a.out)))

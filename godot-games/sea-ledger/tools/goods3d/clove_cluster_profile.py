#!/usr/bin/env python3
"""Exact source five dried clove buds, closed individual stalk/calyx loft.
Reuse existing Godot mesh/GLB and source projection proof; no active adoption.
"""
import argparse,io,json,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt,gaussian_filter1d
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from birds import compact_galliform_source as core
from fish.fish_gltf import GLB
from feather_profile import geometry,sha,blob
RUNTIME_SHA="3bd28aa0c639bfb658de9830cd575046cb8a7c1c8b7f0da1233bc7d3294afaf5"
SOURCE_SHA="a89da22dccc691e313d317dc6dc27e6e204b312589dc6ff5c57537fe14848ccf"
PROFILE="exact_five_clove_source_cluster_v1"
BOX=(400,210,900,770)
# Stem-end -> dried bud apex, x,y, measured representative radius px.
# First and third partly concealed stalk ends are explicitly inferred.
PROFILES=[
 {"name":"upper_left","rank":-2,"hidden_end":True,"stations":[[648,572,2],[636,545,11],[612,489,18],[575,428,21],[529,361,23],[510,333,34],[483,298,52],[475,265,47],[475,232,2]]},
 {"name":"upper_center","rank":1,"hidden_end":False,"stations":[[669,745,2],[667,708,13],[664,636,20],[660,548,24],[659,462,25],[658,383,22],[657,367,32],[655,331,56],[654,302,49],[654,274,15],[654,266,2]]},
 {"name":"upper_right","rank":-1,"hidden_end":True,"stations":[[648,573,2],[680,522,19],[719,455,21],[766,382,23],[800,332,31],[824,296,51],[827,263,44],[822,232,2]]},
 {"name":"lower_left","rank":0,"hidden_end":False,"stations":[[748,690,2],[715,672,9],[672,638,13],[624,597,14],[577,557,18],[546,533,23],[511,508,43],[500,484,46],[484,461,29],[473,451,2]]},
 {"name":"lower_right","rank":2,"hidden_end":False,"stations":[[526,653,2],[562,630,9],[618,588,15],[678,545,19],[739,509,22],[766,494,35],[794,482,47],[808,460,29],[814,442,2]]}
]
def evidence(old,source,rec):
 if sha(old)!=RUNTIME_SHA or sha(source)!=SOURCE_SHA or rec.get("source_sha256")!=SOURCE_SHA or rec.get("source_git_blob")!=blob(source) or rec.get("source_bytes")!=len(source) or rec.get("target_asset_key")!="cloves" or rec.get("platform")!="godot" or rec.get("project_original") is not True or rec.get("source_origin")!="generated_original" or rec.get("source_kind")!="supplemental_side_rear_top_trade_good_reference" or rec.get("existing_runtime",{}).get("model_git_blob")!=blob(old) or rec["existing_runtime"].get("model_bytes")!=len(old) or any(rec.get(k) is not False for k in ("geometry_produced","visual_approval","production_activation","source_semantics_verified")):raise ValueError("exact original and separate generated supplement required")
def source_mask(a):
 if a.shape!=(1024,1536,3):raise ValueError("source dimensions")
 x,y,X,Y=BOX;crop=a[y:Y,x:X];bg=np.median(a[:50].reshape(-1,3),axis=0)
 if bg.min()<100 or bg.max()>200:raise ValueError("neutral source background changed")
 fg=np.max(abs(crop.astype(float)-bg),axis=2)>18
 return crop,fg
def observed_interval(mask,c,perp,r):
 bx,by,_,_=BOX;off=np.arange(-r*1.35,r*1.35+.4,.5);p=c+off[:,None]*perp;xx=np.rint(p[:,0]-bx).astype(int);yy=np.rint(p[:,1]-by).astype(int);good=(xx>=0)&(xx<mask.shape[1])&(yy>=0)&(yy<mask.shape[0]);v=np.zeros(len(off),bool);v[good]=mask[yy[good],xx[good]]
 ids=np.flatnonzero(v)
 if len(ids)<3:return (-r,r,False)
 chunks=np.split(ids,np.where(np.diff(ids)>3)[0]+1);best=min(chunks,key=lambda z:np.min(abs(off[z])) if len(z) else np.inf)
 if np.min(abs(off[best]))>r*.25:return (-r,r,False)
 l,h=float(off[best[0]]),float(off[best[-1]])
 # A new nearby clove may occupy the same projected image; do not use
 # arbitrarily enlarged neighboring contours for a hidden stalk.
 if h-l<r*.55:return (-r,r,False)
 return (max(l,-r*1.15),min(h,r*1.15),True)
def make(old,src,rec,out,lod):
 evidence(old,src,rec);out.mkdir(parents=True,exist_ok=False);a=np.asarray(Image.open(io.BytesIO(src)).convert("RGB"));crop,fg=source_mask(a);P0,_,_=geometry(old);lo,hi=P0.min(0),P0.max(0);H=float(hi[1]-lo[1]);scale=H/515;center=(lo+hi)*.5
 def point(q,dep):return np.array([center[0]+dep*scale,center[1]+(490-q[1])*scale,center[2]+(652-q[0])*scale])
 nearest=distance_transform_edt(~fg,return_distances=False,return_indices=True);texpath=out/"clove_broad_source.png";Image.fromarray(crop[nearest[0],nearest[1]]).resize((768,1024) if lod=="pc" else (384,512),Image.Resampling.LANCZOS).save(texpath)
 G=GLB("Sea Ledger five exact source clove loft");tex=G.tx(texpath,"image/png");G.j["materials"]=[{"name":"actual dried brown bud/stalk source","pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"roughnessFactor":.86,"metallicFactor":0}}];meshes=[];rows=[];N,K=(42,18) if lod=="pc" else (24,10);ang=np.arange(K)*2*np.pi/K;bx,by,BX,BY=BOX
 for p in PROFILES:
  st=np.asarray(p["stations"],float);u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(st[:,:2],axis=0),axis=1))];u/=u[-1]
  fx,fy,fr=[PchipInterpolator(u,st[:,i]) for i in range(3)];ts=np.linspace(0,1,N);samples=[];valid=[]
  for t in ts:
   c=np.array([fx(t),fy(t)]);tangent=core.unit([fx.derivative()(t),fy.derivative()(t)]);perp=np.array([-tangent[1],tangent[0]]);r=float(fr(t));l,h,ok=observed_interval(fg,c,perp,r)
   if t<.27 and p["hidden_end"]:l,h,ok=-r,r,False
   samples.append((l,h));valid.append(ok)
  samples=gaussian_filter1d(np.array(samples),.60,axis=0);samples[0]=[-2,2];samples[-1]=[-1.6,1.6];rings=[];uv=[]
  for i,t in enumerate(ts):
   c=np.array([fx(t),fy(t)]);tangent=core.unit([fx.derivative()(t),fy.derivative()(t)]);perp=np.array([-tangent[1],tangent[0]]);l,h=samples[i];mid=(l+h)*.5;rad=max(1.,(h-l)*.5)
   crown=float(np.clip((t-.72)/.12,0,1));ridge=1+.028*np.cos(4*ang+.4*crown)+.012*np.cos(7*ang+3*t)*crown
   q=c+(mid+rad*np.cos(ang)*ridge)[:,None]*perp
   # The exact side source shows a narrow stack, not a fused clump. Hidden
   # layer order is inferred from broad overlap; taper at separated crown.
   dist=np.linalg.norm(c-[648,550]);dep=p["rank"]*32*(.25+.75*np.exp(-(dist/150)**2))
   depth_rad=rad*(.58+.22*crown)
   rings.append([point(x,dep+depth_rad*np.sin(th)*rr) for x,th,rr in zip(q,ang,ridge)])
   uv.extend(((q-[bx,by])/[BX-bx-1,BY-by-1]).tolist())
  P,T,Norm=core.rings_mesh(rings);uv=np.asarray([*uv,np.mean(uv[:K],0),np.mean(uv[-K:],0)]);meshes.append((p["name"],P,T,Norm,uv))
  rows.append({"name":p["name"],"visible_mask_rows":sum(valid),"total_rows":N,"hidden_end":p["hidden_end"],"source_stations":p["stations"],"depth_order_rank":p["rank"]})
 G.j["nodes"]=[{"name":"cloves","children":list(range(1,len(meshes)+1))}];tris=0
 for name,P,T,N,U in meshes:
  at={"POSITION":G.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":G.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":G.acc(U.astype("<f4"),"VEC2",5126,34962)}
  G.j["meshes"].append({"name":name,"primitives":[{"attributes":at,"indices":G.acc(T.reshape(-1).astype("<u4"),"SCALAR",5125,34963),"material":0}]});G.j["nodes"].append({"name":name,"mesh":len(G.j["meshes"])-1});tris+=len(T)
 if tris>(9000 if lod=="pc" else 3500):raise ValueError("mobile budget")
 G.j.pop("skins");G.j.pop("animations");f=out/(lod+".glb");G.save(f);return f,rows
def fit(raw,src):
 P,T,_=geometry(raw);_,fg=source_mask(np.asarray(Image.open(io.BytesIO(src)).convert("RGB")));x,y,X,Y=BOX;ys,xs=np.where(fg);s=(ys.max()-ys.min())/(P[:,1].max()-P[:,1].min());xc=(xs.min()+xs.max())*.5;yc=(ys.min()+ys.max())*.5
 px=-(P[:,2]-(P[:,2].min()+P[:,2].max())*.5)*s+xc;py=-(P[:,1]-(P[:,1].min()+P[:,1].max())*.5)*s+yc;im=Image.new("1",(X-x,Y-y));d=ImageDraw.Draw(im)
 for tri in T:d.polygon(list(zip(px[tri],py[tri])),fill=1)
 pred=np.asarray(im);return float(np.logical_and(pred,fg).sum()/np.logical_or(pred,fg).sum())
def produce(oldp,sourcep,receiptp,out):
 old=oldp.read_bytes();src=sourcep.read_bytes();rr=receiptp.read_bytes();rec=json.loads(rr);evidence(old,src,rec);out.mkdir(parents=True,exist_ok=False);rows=[]
 for lod in ("pc","mobile"):
  f,r=make(old,src,rec,out/lod,lod);raw=f.read_bytes();P,T,_=geometry(raw);rows.append({"lod":lod,"candidate":lod+"/"+f.name,"sha256":sha(raw),"bytes":len(raw),"triangles":len(T),"fit_iou":fit(raw,src),"visible_clusters":r,"actual_bounds":[P.min(0).tolist(),P.max(0).tolist()]})
 m={"schema":"sea-ledger-clove-source-stage-v1","profile":PROFILE,"runtime_sha256":sha(old),"source_sha256":sha(src),"source_receipt_sha256":sha(rr),"legacy_broad_iou":fit(old,src),"rows":rows,"source_limit":"Five visible distinct dried clove heads and stalks, source broad reverse/side/narrow edge. Occluded ends, hidden depth order, calyx micro-ridge relief and rear source color extrapolation inferred; no physical scan, botanical certification or new slot.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"manifest.json").write_text(json.dumps(m,indent=2)+"\n");return m
if __name__=="__main__":
 p=argparse.ArgumentParser();p.add_argument("--source",type=Path,required=True);p.add_argument("--reference",type=Path,required=True);p.add_argument("--receipt",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args();print(json.dumps(produce(a.source,a.reference,a.receipt,a.out)))

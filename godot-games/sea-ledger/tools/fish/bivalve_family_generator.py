#!/usr/bin/env python3
"""Source-driven bivalve family extension; exact legacy oyster producer unchanged."""
import argparse, json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import distance_transform_edt
from fish_gltf import GLB
from swim_motion import quat_axis
from bivalve_generator import (sha,isolate,profiles,normal_mesh,add_tissue,CLIPS,
 MANTLE_BOX,MANTLE_POLYGON,HINGE_BOX,ligament as legacy_ligament)
PROFILE=json.loads(Path(__file__).with_name("bivalve_family_profiles.json").read_text())
for _p in PROFILE.values():_p["size"]=tuple(_p["size"])
def ligament(lower,upper,lod,pr):
    p,t,n,uv,jo,we,m=legacy_ligament(lower,upper,lod)
    m["hinge_patch"]=pr["hinge_box"]
    return p,t,n,uv,jo,we,m
def dorsal_panel(rgb,pr):
 a,b,c,d=pr.get("closed_box",(0,0,456,722))
 panel=rgb[b:d,a:c]
 return panel[::-1] if pr.get("closed_hinge_edge")=="top" else panel

def measure(rgb,pr):
 panel=dorsal_panel(rgb,pr)
 dm,db=isolate(panel,(0,0,panel.shape[1],panel.shape[0]))
 sm,sb=isolate(rgb,tuple(pr.get("edge_box",(465,198,1254,498))))
 minimum=pr.get("minimum_panel_extents",[650,350,690])
 if db[3]-db[1]<minimum[0] or db[2]-db[0]<minimum[1] or sb[2]-sb[0]<minimum[2]:raise ValueError("exact shell views unavailable")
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

def side_height(pr,side,x,z,db,upper):
 xs,lo,hi,sb=side
 size=pr["length_m"]
 if pr.get("edge_axis","longitudinal")=="transverse":
  # Edge panel depicts transverse shell width rather than hinge-to-rim length.
  width=size*(db[2]-db[0])/(db[3]-db[1])
  f=float(np.clip(x/width+.5,0,1));edge_width_m=width
 else:
  f=float(np.clip(z/size,0,1));edge_width_m=size
 px=sb[0]+f*(sb[2]-sb[0]);seam=pr.get("edge_seam",137.)
 h=(seam-np.interp(px,xs,lo)) if upper else (np.interp(px,xs,hi)-seam)
 return max(4.,h)*edge_width_m/(sb[2]-sb[0])

def valve(dm,db,center,hinge,side,upper,lod,pr):
 sectors,rings=(128,28) if lod=="pc" else (72,15)
 theta,edge=profiles(dm,db,center,sectors)
 cx,cy=center;hx,hy=hinge;xs,lo,hi,sb=side
 size=pr["length_m"];scale=size/(db[3]-db[1]);sign=1 if upper else -1
 p=[];uv=[];faces=[[],[],[]];ringids=[]
 def point(x,y,r,outer):
  z=max(.0005,(hy-y)*scale);xx=(x-hx)*scale
  height=side_height(pr,side,xx,z,db,upper); broad=max(0,1-r*r)**.64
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

def texture(rgb,dm,db,out,pr):
 nearest=distance_transform_edt(~dm,return_distances=False,return_indices=True);ext=dorsal_panel(rgb,pr)[nearest[0],nearest[1]]
 a,b,c,d=db; ext=Image.fromarray(ext[b:d+1,a:c+1]).resize((512,768),Image.Resampling.LANCZOS);ext.save(out/"exterior.png")
 # Pearl region sampled directly from open upper valve interior; perspective
 # and hidden lower valve texture are approximated, not asserted measured.
 a,b,c,d=pr.get("nacre_box",(565,716,745,805));inn=Image.fromarray(rgb[b:d,a:c]).resize((512,768),Image.Resampling.LANCZOS);inn.save(out/"nacre.png")
 return out/"exterior.png",out/"nacre.png"

def soft_sources(rgb,out,pr):
 x0,y0,x1,y1=pr.get("mantle_box",MANTLE_BOX)
 im=Image.new("1",(x1-x0,y1-y0));ImageDraw.Draw(im).polygon([(x-x0,y-y0) for x,y in pr.get("mantle_polygon",MANTLE_POLYGON)],fill=1)
 m=np.asarray(im,dtype=bool);yy,xx=np.where(m);center=(float(xx.mean()),float(yy.mean()))
 near=distance_transform_edt(~m,return_distances=False,return_indices=True)
 patch=rgb[y0:y1,x0:x1][near[0],near[1]]
 im=Image.fromarray(patch).resize((512,256),Image.Resampling.LANCZOS);im.save(out/"mantle.png")
 a,b,c,d=pr.get("hinge_box",HINGE_BOX)
 # This visible species-specific patch supplies ligament colour, not its depth.
 Image.fromarray(rgb[b:d,a:c]).resize((128,128),Image.Resampling.LANCZOS).save(out/"ligament.png")
 return m,center,patch

def mantle(dm,db,center,hinge,side,source,lod,lower,pr):
 sectors,rings=(72,20) if lod=="pc" else (48,12)
 theta,edge=profiles(dm,db,center,sectors)
 mask,src_center,patch=source
 # Image x runs hinge-to-rim; image y runs across the valve. Measure real
 # asymmetrical source contour along the matching directions.
 scx,scy=src_center;cx,cy=center;hx,hy=hinge;xs,lo,hi,sb=side
 src_edge=[]
 for th in theta:
  # dorsal y negative = away from hinge; map into oblique photo x positive.
  rr=np.arange(0,400,.5);x=np.rint(scx-rr*np.sin(th)).astype(int);y=np.rint(scy+rr*np.cos(th)).astype(int)
  v=(x>=0)&(x<mask.shape[1])&(y>=0)&(y<mask.shape[0]);hit=np.zeros(len(rr),bool);hit[v]=mask[y[v],x[v]]
  ii=np.flatnonzero(hit)
  if len(ii)<5 or ii[0]!=0:raise ValueError("source mantle landmarks incompatible")
  src_edge.append(rr[ii[-1]]-.2)
 src_edge=np.asarray(src_edge)
 size=pr["length_m"];scale=size/(db[3]-db[1])
 # Retain source shape deviations, but clip the projected body to the
 # independently measured shell cavity. The unavailable depth is inferred.
 expected=np.sqrt((mask.shape[1]*.46*np.sin(theta))**2+(mask.shape[0]*.46*np.cos(theta))**2)
 radius_fraction=np.clip(.76*src_edge/np.maximum(expected,1),.50,.85)
 pos=[];uv=[];faces=[];rings_ids=[];clear=[]
 inner=lower[0][len(lower[0])//2:];floor_model=LinearNDInterpolator(inner[:,[0,2]],inner[:,1]);attachment=[]
 for upper in (True,False):
  ids=[];center_id=len(pos)
  for ir in range(rings+1):
   count=1 if ir==0 else sectors;r=ir/rings
   ids.append(list(range(len(pos),len(pos)+count)))
   for k in range(count):
    th=theta[k];r_shell=r*radius_fraction[k]
    px=cx+r_shell*edge[k]*math.cos(th);py=cy+r_shell*edge[k]*math.sin(th)
    z=(hy-py)*scale;x=(px-hx)*scale
    height=side_height(pr,side,x,z,db,False)
    floor=float(floor_model(x,z))
    if not math.isfinite(floor):raise ValueError('mantle extends beyond measured inner shell')
    analytic=-.0005-height*max(0,1-r_shell*r_shell)**.64
    if abs(floor-analytic)>.002:raise ValueError('mantle depth model disagrees with shell surface')
    # A low central fullness with folded mantle edge. Stay below closed seam.
    sx=scx-r*src_edge[k]*math.sin(th);sy=scy+r*src_edge[k]*math.cos(th)
    lum=float(patch[int(np.clip(sy,0,patch.shape[0]-1)),int(np.clip(sx,0,patch.shape[1]-1))].mean())/255
    depth=abs(floor)
    shape=.40+.37*(1-r*r)+.04*math.sin(16*r+3*math.cos(th))*(r*r)+.08*(lum-.5)
    top=min(-.0015,floor+depth*shape)
    bottom=floor-.00005
    attachment.append(bottom-floor)
    if top<bottom+.0002:top=bottom+.0002
    if upper:clear.append(-top)
    pos.append([x,top if upper else bottom,z]);uv.append([sx/(mask.shape[1]-1),sy/(mask.shape[0]-1)])
  for k in range(sectors):
   j=(k+1)%sectors;faces.append([center_id,ids[1][k],ids[1][j]] if upper else [center_id,ids[1][j],ids[1][k]])
   for ir in range(1,rings):
    a,b,c,d=ids[ir][k],ids[ir][j],ids[ir+1][k],ids[ir+1][j]
    faces.extend([[a,c,d],[a,d,b]] if upper else [[a,d,c],[a,b,d]])
  rings_ids.append(ids[-1])
 for k in range(sectors):
  j=(k+1)%sectors;a,b=rings_ids[0][k],rings_ids[0][j];c,d=rings_ids[1][k],rings_ids[1][j]
  faces.extend([[a,c,d],[a,d,b]])
 p,t,n,m=normal_mesh(pos,faces);m.update({"minimum_closed_seam_clearance_m":min(clear),"visible_source_polygon":pr.get("mantle_polygon",MANTLE_POLYGON),"depth_inferred":True,"actual_surface_outside_vertices":0,"maximum_attachment_inset_m":abs(min(attachment))})
 jo=np.zeros((len(p),4),dtype="u1");jo[:,0]=1;we=np.zeros((len(p),4),dtype="<f4");we[:,0]=1
 return p,t,n,np.asarray(uv),jo,we,m

def produce(reference,out,species,lod):
 pr=PROFILE[species]
 if sha(reference)!=pr["sha"]:raise ValueError("exact source hash mismatch")
 im=Image.open(reference)
 if im.mode!="RGB" or im.size!=pr["size"]:raise ValueError("source format mismatch")
 rgb=np.asarray(im);dm,db,center,hinge,side=measure(rgb,pr)
 out.mkdir(parents=True,exist_ok=False)
 g=GLB("Sea Ledger source-bound bivalve v2");j=g.j;t0,t1=texture(rgb,dm,db,out,pr)
 tx0=g.tx(t0,"image/png");tx1=g.tx(t1,"image/png")
 j["materials"]=[{"name":"Observed outer shell texture; lower surface inferred","pbrMetallicRoughness":{"baseColorTexture":{"index":tx0},"metallicFactor":0,"roughnessFactor":.80}},{"name":"Observed nacre sample; inferred interior projection","pbrMetallicRoughness":{"baseColorTexture":{"index":tx1},"metallicFactor":0,"roughnessFactor":.31}}]
 j["nodes"]=[{"name":pr["key"],"children":[1]},{"name":"root","children":[2,3]},{"name":"lower_valve_hinge"},{"name":"upper_valve_hinge"}]
 ib=np.tile(np.eye(4),(3,1,1))
 j["skins"]=[{"joints":[1,2,3],"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)}]
 metrics={};valves=[]
 for upper in (False,True):
  p,t,n,uv,sizes,st=valve(dm,db,center,hinge,side,upper,lod,pr);key="upper" if upper else "lower"
  valves.append((p,t,n,uv,sizes,st));metrics[key]=st;jo=np.zeros((len(p),4),dtype="u1");jo[:,0]=2 if upper else 1;we=np.zeros((len(p),4),dtype="<f4");we[:,0]=1
  att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo,"VEC4",5121,34962),"WEIGHTS_0":g.acc(we,"VEC4",5126,34962)}
  primitives=[];off=0
  for count,mat in zip(sizes,(0,1,0)):
   primitives.append({"attributes":att,"indices":g.acc(t[off:off+count].reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat});off+=count
  j["meshes"].append({"name":key+" rigid shell valve","primitives":primitives});j["nodes"].append({"name":key+" shell","mesh":len(j["meshes"])-1,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
 source=soft_sources(rgb,out,pr)
 for fn,name,rough in (("mantle.png","Observed mantle tissue; inferred depth",.42),("ligament.png","Observed hinge tissue; inferred depth",.6)):
  tx=g.tx(out/fn,"image/png");j["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"metallicFactor":0,"roughnessFactor":rough}})
 metrics["mantle"]=add_tissue(g,mantle(dm,db,center,hinge,side,source,lod,valves[0],pr),"attached mantle and body",2)
 metrics["ligament"]=add_tissue(g,ligament(*valves,lod,pr),"hinge ligament",3)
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
 doc={"schema":"sea-ledger-bivalve-candidate-v2","species":species,"asset_key":pr["key"],"source_sha256":sha(reference),"source_bytes":reference.stat().st_size,"lod":lod,"glb":glb.name,"glb_sha256":sha(glb),"geometry":metrics,"clips":list(CLIPS),"hinge_m":[0,0,0],"dorsal_bounds":db,"side_bounds":side[3],"approximation":"Valve thickness, underside, tissue depth and hinge 3D structure are inferred. The visible mantle/hinge source landmarks and textures are used; not exact anatomical reconstruction.","visual_approval":False,"production_activation":False,"native_render_verified":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(doc,indent=2)+"\n");return doc
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=tuple(PROFILE),required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.species,a.lod)))

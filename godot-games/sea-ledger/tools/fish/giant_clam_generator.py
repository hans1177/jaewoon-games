#!/usr/bin/env python3
"""Three observed giant-clam sources: source-bound articulated review, not a scan.
Rear projected fan outline + closed lip height + open mantle color. Hidden depth
and underside are bounded artistic inference, and no gameplay activation.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt
from fish_gltf import GLB
from swim_motion import quat_axis
from bivalve_generator import isolate,normal_mesh
SOURCES=("56fd2734abd2bca225f603eb31927d7165cc85b75a9b5c192b738d942914d0ba","c25ec960a48e82a3fbedadf790cce5cf7955ddd787c0cb54c6f5ec0c1eafcff9","8d60a71e6c2c9e1405ea04ba175458ee620e9aad1e3837e7fd2a8e1be4cde03b")
WIDTH=.72 # authoring scale only, not biological size measurement
CLIPS={"Idle":(6.,4.,6.,4.),"Open":(3.6,4.,26.,26.),"Inspect_Open":(4.,26.,28.,26.),"Close":(3.2,26.,4.,4.),"Alert_Close":(1.2,26.,4.,4.)}
HINGE=(615.,956.)
LIGAMENT_POLY=[(432,944),(484,936),(559,933),(634,937),(698,934),(770,942),(800,950),(794,964),(744,975),(661,980),(581,979),(498,972),(445,965),(430,953)]
# Hand-observed visible upper/lower blue-brown tissue boundaries in original
# open top projection. Do not substitute closed exterior or oyster flesh.
MANTLE_UP=[(215,189),(270,151),(302,112),(337,107),(374,135),(407,126),(446,81),(479,67),(506,80),(535,125),(572,155),(608,136),(645,82),(680,65),(713,86),(741,140),(780,153),(808,129),(839,106),(871,111),(900,148),(929,175),(954,174),(991,191),(1023,211),(1003,231),(900,239),(770,244),(630,244),(500,240),(370,240),(256,233),(221,218)]
MANTLE_LO=[(218,240),(280,234),(380,237),(500,233),(630,229),(760,237),(900,240),(1008,239),(1025,263),(994,283),(955,297),(925,318),(887,343),(858,344),(832,321),(806,302),(772,313),(742,355),(704,374),(670,344),(640,316),(611,303),(570,315),(542,355),(509,379),(474,365),(442,327),(411,314),(383,323),(350,342),(322,330),(285,299),(250,275)]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def open_exact(paths):
 out=[]
 for p,want in zip(paths,SOURCES):
  if sha(p)!=want:raise ValueError("source identity changed")
  im=Image.open(p)
  if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("source format changed")
  out.append(np.asarray(im))
 return out
def bounds_profile(mask,center,n):
 cx,cy=center;theta=np.arange(n)*2*math.pi/n;rr=np.arange(0,1000,.5);edge=[]
 for th in theta:
  x=np.rint(cx+rr*np.cos(th)).astype(int);y=np.rint(cy+rr*np.sin(th)).astype(int);ok=(x>=0)&(x<mask.shape[1])&(y>=0)&(y<mask.shape[0])
  hit=np.zeros(len(rr),bool);hit[ok]=mask[y[ok],x[ok]];ii=np.flatnonzero(hit)
  if not len(ii) or ii[0]!=0:raise ValueError("rear silhouette not star-shaped about selected center")
  edge.append(rr[ii[-1]]-.5)
 return theta,np.array(edge)
def measure(closed,rear):
 dm,db=isolate(rear,(0,0,1254,1254));top,tb=isolate(closed,(5,5,1249,447))
 if db!=[32,236,1221,1008] or tb!=[188,2,1032,434]:raise ValueError("exact observed source contour changed")
 yy,xx=np.where(dm);center=(float(xx.mean()),float(yy.mean()))
 xs=[];lo=[];hi=[]
 for x in range(tb[0]+2,tb[2]-1):
  ys=np.where(top[:,x])[0]
  if len(ys):
   xs.append(x+5);lo.append(ys[0]+5);hi.append(ys[-1]+5)
 if len(xs)<800:raise ValueError("closed lip contour incomplete")
 # Projected radial cross-section maxima normalize each observed closed
 # transverse height, rather than making a generic uniform bowl.
 theta,edge=bounds_profile(dm,center,300);dmax=np.zeros(1254)
 for r in np.linspace(0,1,101):
  px=np.clip(np.rint(center[0]+r*edge*np.cos(theta)).astype(int),0,1253)
  np.maximum.at(dmax,px,max(0.,1-r*r)**.64)
 valid=np.where(dmax>.01)[0]
 norm=np.interp(np.arange(1254),valid,dmax[valid])
 return dm,db,center,np.array(xs),np.array(lo),np.array(hi),norm,top
def patch_texture(rgb,poly,path,size=(512,256)):
 xx=[p[0] for p in poly];yy=[p[1] for p in poly];a,b,c,d=min(xx),min(yy),max(xx)+1,max(yy)+1
 im=Image.new("1",(c-a,d-b));ImageDraw.Draw(im).polygon([(x-a,y-b) for x,y in poly],fill=1);mask=np.asarray(im,dtype=bool)
 nearest=distance_transform_edt(~mask,return_distances=False,return_indices=True)
 raw=rgb[b:d,a:c][nearest[0],nearest[1]];Image.fromarray(raw).resize(size,Image.Resampling.LANCZOS).save(path)
def exterior_texture(rear,mask,db,path):
 nearest=distance_transform_edt(~mask,return_distances=False,return_indices=True)
 raw=rear[nearest[0],nearest[1]];a,b,c,d=db;Image.fromarray(raw[b:d+1,a:c+1]).resize((768,512),Image.Resampling.LANCZOS).save(path)
def mesh_arrays(points,uv,faces):
 p,t,n,m=normal_mesh(points,faces)
 if not np.all(np.isfinite(p)) or not np.all(np.isfinite(n)):raise ValueError("nonfinite shell")
 return p,t,n,np.asarray(uv),m
def closed_layers(theta,edge,center,rings,point):
 n=len(theta);p=[];uv=[];face=[[],[],[]];end=[]
 for outer in (True,False):
  ids=[];center_id=len(p);q,tex=point(center[0],center[1],0,outer);p.append(q);uv.append(tex)
  for ir in range(1,rings+1):
   r=ir/rings;ids.append(list(range(len(p),len(p)+n)))
   for k,th in enumerate(theta):
    x=center[0]+r*edge[k]*math.cos(th);y=center[1]+r*edge[k]*math.sin(th)
    q,tex=point(x,y,r,outer);p.append(q);uv.append(tex)
  ft=face[0 if outer else 1]
  for i in range(n):
   j=(i+1)%n;ft.append([center_id,ids[0][i],ids[0][j]] if outer else [center_id,ids[0][j],ids[0][i]])
   for k in range(rings-1):
    a,b,c,d=ids[k][i],ids[k][j],ids[k+1][i],ids[k+1][j]
    ft.extend([[a,c,d],[a,d,b]] if outer else [[a,d,c],[a,b,d]])
  end.append(ids[-1])
 for i in range(n):
  j=(i+1)%n;a,b=end[0][i],end[0][j];c,d=end[1][i],end[1][j];face[2].extend([[a,c,d],[a,d,b]])
 return (*mesh_arrays(p,uv,np.concatenate(face)),[len(f) for f in face])
def authored_point(measured,x,y,r,upper):
 dm,db,center,xs,lo,hi,norm,_=measured;scale=WIDTH/(db[2]-db[0]);hx,hy=HINGE
 xx=(x-hx)*scale
 # Rear extension posterior to visible hinge is limited to 12 mm art scale;
 # its true longitudinal depth is not measured. Preserve radial plan ordering.
 z=(hy-y)*scale if y<=hy else -.012*(y-hy)/(db[3]-hy)
 q=193+(x-db[0])/(db[2]-db[0])*(1037-193)
 h=(227-float(np.interp(q,xs,lo))) if upper else (float(np.interp(q,xs,hi))-227)
 height=max(6.,h)*WIDTH/(1037-193)
 # Observed closed outline sets transverse height. Interior thickness and
 # rear projective plan-to-depth are artistically inferred. Keep valve clear
 # of opposite valve during the bounded opening; posterior is not a joint.
 gap=.0025+.009*max(0.,min(1.,(y-(hy-20))/72))
 dome=min(1.05,max(0.,1-r*r)**.64/max(.08,float(np.interp(x,np.arange(1254),norm))))
 return xx,z,gap+height*dome
def valve(measured,theta,edge,rings,upper):
 dm,db,center,*_=measured;sign=1 if upper else -1
 def point(x,y,r,outer):
  xx,z,h=authored_point(measured,x,y,r,upper)
  # 1–3mm shell thickness authoring, not observed physical measurement.
  thick=.0015+.0015*max(0,1-r*r)
  uv=[(x-db[0])/(db[2]-db[0]),(y-db[1])/(db[3]-db[1])]
  return [xx,sign*(h+(thick if outer else 0)),z],uv
 return closed_layers(theta,edge,center,rings,point)
def lining(measured,theta,edge,outer_rings,upper,shell):
 dm,db,center,*_=measured;sign=1 if upper else -1
 rings=outer_rings-2;fraction=rings/outer_rings
 inner=shell[0][len(shell[0])//2:]
 lookup={(round(float(x),8),round(float(z),8)):float(y) for x,y,z in inner}
 attached=[]
 def point(x,y,r,outer):
  # Shared radial shell grid: sample the inner face at identical shell-space
  # coordinates, not freely floating mantle. Rims are shortened to reserve
  # closed seam clearance. Depth is inferred, texture is original open tissue.
  xx,z,h=authored_point(measured,x,y,r*fraction,upper)
  actual=lookup.get((round(float(xx),8),round(float(z),8)))
  if actual is None or actual*sign<=0 or abs(abs(actual)-h)>1e-8:raise ValueError("mantle is outside exact attached inner shell grid")
  h=abs(actual)
  if outer:attached.append(.00015)
  tissue=max(.0007,min(.019+h*.04,h-.0012))*(.55+.45*(1-r*r))
  uv=[.5+(x-center[0])/(db[2]-db[0]),.5+(y-center[1])/(db[3]-db[1])]
  return [xx,sign*(h+.00015 if outer else h-tissue),z],uv
 result=closed_layers(theta,edge*fraction,center,rings,point)
 result[4].update(actual_inner_grid_attachment_vertices=len(attached),max_attachment_inset_m=max(attached))
 return result
def ligament_mesh(n=32):
 # Visible rear brown strip is a bounded decorative flexible hinge covering;
 # not a measured biomechanical ligament or claim of hidden anatomy.
 p=[];uv=[];f=[];nx=8
 for i in range(nx+1):
  u=i/nx;x=-.105+.210*u
  for k in range(n):
   t=2*math.pi*k/n;p.append([x,.008*math.cos(t),-.003+.005*math.sin(t)]);uv.append([u,k/n])
 for i in range(nx):
  for k in range(n):
   j=(k+1)%n;a=i*n+k;b=i*n+j;c=(i+1)*n+k;d=(i+1)*n+j;f.extend([[a,c,d],[a,d,b]])
 for i in (0,nx):
  idx=len(p);p.append([-.105+.210*i/nx,0,-.003]);uv.append([i/nx,.5])
  for k in range(n):
   j=(k+1)%n;f.append([idx,i*n+k,i*n+j] if i==0 else [idx,i*n+j,i*n+k])
 return (*mesh_arrays(p,uv,f),[len(f)])
def add_mesh(g,name,parts):
 j=g.j;prims=[]
 for p,t,n,uv,metrics,sizes,bone,material_ids in parts:
  jo=np.zeros((len(p),4),dtype="u1");jo[:,0]=bone;we=np.zeros((len(p),4),dtype="<f4");we[:,0]=1
  att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo,"VEC4",5121,34962),"WEIGHTS_0":g.acc(we,"VEC4",5126,34962)}
  off=0
  if len(set(material_ids))==1 and len(sizes)==len(material_ids):
   sizes=[sum(sizes)];material_ids=[material_ids[0]]
  for count,mat in zip(sizes,material_ids):
   prims.append({"attributes":att,"indices":g.acc(t[off:off+count].reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat});off+=count
  if off!=len(t):raise ValueError("surface partition mismatch")
 j["meshes"].append({"name":name,"primitives":prims});j["nodes"].append({"name":name,"mesh":len(j["meshes"])-1,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
def projection_fits(parts,measured):
 dm,db,center,xs,lo,hi,norm,top=measured
 masks=[Image.new("1",(1254,1254)),Image.new("1",(1244,442))]
 draws=[ImageDraw.Draw(m) for m in masks]
 scale=WIDTH/(db[2]-db[0]);hx,hy=HINGE
 for part in parts:
  p,t=part[:2]
  x=p[:,0]/scale+hx;z=p[:,2]
  y=np.where(z>=0,hy-z/scale,hy-z*(db[3]-hy)/.012)
  rear=np.column_stack((x,y))
  lip=np.column_stack((193+(x-db[0])/(db[2]-db[0])*(1037-193)-5,227-p[:,1]/(WIDTH/(1037-193))-5))
  for d,q in zip(draws,(rear,lip)):
   for tri in t:d.polygon([tuple(q[k]) for k in tri],fill=1)
 ans=[]
 for mask,source in zip(masks,(dm,top)):
  a=np.asarray(mask,dtype=bool);ans.append(float(np.count_nonzero(a&source)/np.count_nonzero(a|source)))
 return {"rear_projected_outline_iou":ans[0],"closed_lip_projected_outline_iou":ans[1]}
def produce(original,closed,rear,out,lod):
 op,cl,rr=open_exact((original,closed,rear));meas=measure(cl,rr);dm,db,center,*_=meas
 sectors,rings=(88,23) if lod=="pc" else (48,12)
 theta,edge=bounds_profile(dm,center,sectors)
 out.mkdir(parents=True,exist_ok=False)
 exterior_texture(rr,dm,db,out/"shell.png")
 patch_texture(op,MANTLE_UP,out/"mantle_upper.png");patch_texture(op,MANTLE_LO,out/"mantle_lower.png");patch_texture(rr,LIGAMENT_POLY,out/"ligament.png",(256,64))
 g=GLB("Sea Ledger exact giant clam three-source review");j=g.j
 for fn,name,rough in (("shell.png","Observed rear shell exterior; hidden shell surface inferred",.78),("mantle_upper.png","Observed upper open mantle color; depth inferred",.48),("mantle_lower.png","Observed lower open mantle color; depth inferred",.48),("ligament.png","Observed rear hinge strip color; depth inferred",.7)):
  tx=g.tx(out/fn,"image/png");j["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"metallicFactor":0,"roughnessFactor":rough}})
 j["nodes"]=[{"name":"zoo_giant_clam","children":[1]},{"name":"root","children":[2,3]},{"name":"lower_valve_hinge"},{"name":"upper_valve_hinge"}]
 j["skins"]=[{"joints":[1,2,3],"skeleton":1,"inverseBindMatrices":g.acc(np.tile(np.eye(4),(3,1,1)).reshape(-1,16).astype("<f4"),"MAT4",5126)}]
 lower=valve(meas,theta,edge,rings,False);upper=valve(meas,theta,edge,rings,True);ml=lining(meas,theta,edge,rings,False,lower);mu=lining(meas,theta,edge,rings,True,upper);lig=ligament_mesh(32 if lod=="pc" else 16)
 # Check every authored moving vertex against the separating seam plane
 # at all sampled angles. Shell/lining on same bone deliberately remain
 # connected; fixed visible rear ligament spans the hinge.
 angles=np.linspace(4,28,121);min_clear=float("inf")
 for ang in angles:
  q=math.radians(ang)
  for part in (upper,mu):
   y=part[0][:,1]*math.cos(q)+part[0][:,2]*math.sin(q); min_clear=min(min_clear,float(y.min()))
 lower_max=max(float(lower[0][:,1].max()),float(ml[0][:,1].max()))
 fits=projection_fits((lower,upper),meas)
 if min_clear<=0 or lower_max>=0:raise ValueError("valve crosses opposed seam plane")
 add_mesh(g,"lower shell valve",[(*lower,1,[0,0,0])]);add_mesh(g,"upper shell valve",[(*upper,2,[0,0,0])])
 add_mesh(g,"paired observed mantle linings",[(*ml,1,[2,2,2]),(*mu,2,[1,1,1])]);add_mesh(g,"visible rear hinge covering",[(*lig,0,[3])])
 for name,(duration,start,peak,end) in CLIPS.items():
  tt=np.linspace(0,duration,round(duration*30)+1,dtype="<f4");rots=[]
  for f in tt/duration:
   u=float(f)*2 if f<.5 else (float(f)-.5)*2;s=u*u*(3-2*u);a=start+(peak-start)*s if f<.5 else peak+(end-peak)*s
   rots.append(quat_axis(-math.radians(a),0))
  ti=g.acc(tt,"SCALAR",5126,mm=True);ai=g.acc(np.array(rots,dtype="<f4"),"VEC4",5126);j["animations"].append({"name":name,"samplers":[{"input":ti,"output":ai,"interpolation":"LINEAR"}],"channels":[{"sampler":0,"target":{"node":3,"path":"rotation"}}]})
 glb=out/"zoo_giant_clam_original.glb";g.save(glb)
 geo={k:part[4] for k,part in zip(("lower","upper","mantle_lower","mantle_upper","hinge_covering"),(lower,upper,ml,mu,lig))}
 rec={"schema":"sea-ledger-giant-clam-three-source-candidate-v1","species":"giant_clam","asset_key":"zoo_giant_clam","source_sha256":SOURCES[0],"source_parent_sha256s":list(SOURCES[1:]),"source_bytes":original.stat().st_size,"lod":lod,"glb":glb.name,"glb_sha256":sha(glb),"geometry":geo,"triangles":sum(x["triangles"] for x in geo.values()),"clips":list(CLIPS),"observed_rear_bbox":db,"observed_hinge_center_px":list(HINGE),"seam_plane_motion":{"angle_samples":len(angles),"moving_min_y_m":min_clear,"fixed_max_y_m":lower_max},"source_projection_fits":fits,"authoring_width_m":WIDTH,"approximation":"Rear projected outline, observed closed transverse lip heights and mantle textures are used. True orthographic depth, lower shell surface, shell thickness and ligament depth are bounded artistic inference. Mantle opening appearance is mapped texture, not an asserted anatomically open cavity. No scientific scan.","status":"REVIEW_HOLD","visual_approval":False,"production_activation":False,"native_render_verified":False}
 (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--original",type=Path,required=True);p.add_argument("--closed",type=Path,required=True);p.add_argument("--rear",type=Path,required=True);p.add_argument("--out",type=Path,required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.original,a.closed,a.rear,a.out,a.lod)))

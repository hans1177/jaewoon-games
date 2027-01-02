import json,struct,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from birds import penguin_family_source as common
def check(model,source,profile):
 d=json.loads(Path(profile).read_text())["profiles"]["puffin"];v=common.views(Path(source),d)
 b=Path(model).read_bytes();n=struct.unpack_from("<I",b,12)[0];g=json.loads(b[20:20+n]);buf=b[28+n:]
 def read(i):
  a=g["accessors"][i];vv=g["bufferViews"][a["bufferView"]];dt={5126:"<f4",5123:"<u2",5125:"<u4",5121:"u1"}[a["componentType"]];k={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
  return np.frombuffer(buf,dt,count=a["count"]*k,offset=vv.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
 ps=g["meshes"][0]["primitives"];P=read(ps[0]["attributes"]["POSITION"]).astype(float);T=read(ps[0]["indices"]).reshape(-1,3)
 ss=d["authoring_height_m"]/(v[0][1].shape[0]-1);fs=d["authoring_height_m"]/(v[1][1].shape[0]-1);ground=v[0][2][3]-1
 ious=[]
 for i,(view,polygon) in enumerate(zip(v[:2],(d["side_body_clip"],d["front_body_clip"]))):
  rgb,m,box,count=view;x,y,_,_=box;im=Image.new("1",(m.shape[1],m.shape[0]));ImageDraw.Draw(im).polygon([(a-x,c-y) for a,c in polygon],fill=1);true=m&np.asarray(im,dtype=bool)
  # Compare only source body, not separated bill, feet, tail or spread wing.
  if i==0:
   yy=np.arange(m.shape[0])+y;xx=np.arange(m.shape[1])+x
   true &= (yy[:,None]<=d["side_core_bottom_y"])
   beak=(yy>=d["side_beak_cut_y"][0])&(yy<=d["side_beak_cut_y"][1]);true[beak]&=xx[None,:]>=d["side_beak_base"][0]-5
   for k,y0 in enumerate(yy):
    if y0>d["side_tail_base"][1]-85:true[k]&=xx<=d["side_tail_base"][0]+26+max(0,y0-d["side_tail_base"][1])*.65
   xy=np.c_[d["side_origin_x"]-P[:,2]/ss-x,ground-P[:,1]/ss-y]
  else:
   fy=np.interp(ground-P[:,1]/ss,np.asarray(d["front_landmark_rows"])[:,0],np.asarray(d["front_landmark_rows"])[:,1])-y
   true[int(np.interp(d["side_core_bottom_y"],np.asarray(d["front_landmark_rows"])[:,0],np.asarray(d["front_landmark_rows"])[:,1])-y)+2:]=False
   xy=np.c_[d["front_center_x"]+P[:,0]/fs-x,fy]
  im=Image.new("1",(m.shape[1],m.shape[0]));dr=ImageDraw.Draw(im)
  for tr in T:dr.polygon([tuple(xy[k]) for k in tr],fill=1)
  pred=np.asarray(im);ious.append(float(np.logical_and(pred,true).sum()/np.logical_or(pred,true).sum()))
 full=[]
 for i,(rgb,m,box,count) in enumerate(v[:2]):
  x,y,_,_=box;im=Image.new("1",(m.shape[1],m.shape[0]));dr=ImageDraw.Draw(im)
  for part in ps:
   pp=read(part["attributes"]["POSITION"]).astype(float);tt=read(part["indices"]).reshape(-1,3)
   xy=np.c_[d["side_origin_x"]-pp[:,2]/ss-x,ground-pp[:,1]/ss-y] if i==0 else np.c_[d["front_center_x"]+pp[:,0]/fs-x,np.interp(ground-pp[:,1]/ss,np.asarray(d["front_landmark_rows"])[:,0],np.asarray(d["front_landmark_rows"])[:,1])-y]
   for tri in tt:dr.polygon([tuple(xy[k]) for k in tri],fill=1)
  pred=np.asarray(im);full.append(float(np.logical_and(pred,m).sum()/np.logical_or(pred,m).sum()))
 # Actual wing and tail exact rest containment. Separate intentional overlaps,
 # no assertion of closed printable whole bird.
 tr=P[T];ax,ay,az=tr[:,0,:].T;by,bz=(tr[:,1,:]-tr[:,0,:])[:,1:].T;cy,cz=(tr[:,2,:]-tr[:,0,:])[:,1:].T;det=by*cz-bz*cy;valid=abs(det)>1e-14;D=np.where(valid,det,1)
 def inside(p):
  yy=p[1]-ay+1e-9;zz=p[2]-az+2e-9;aa=(yy*cz-zz*cy)/D;bb=(by*zz-bz*yy)/D;xx=ax+aa*(tr[:,1,0]-ax)+bb*(tr[:,2,0]-ax)
  return np.count_nonzero(valid&(aa>=0)&(bb>=0)&(aa+bb<=1)&(xx>p[0]+1e-10))%2==1
 attach={}
 for name,p in zip(("wing_L","wing_R","tail","bill"),[ps[-3],ps[-2],ps[-1],ps[-4]]):
  vv=read(p["attributes"]["POSITION"]).astype(float);attach[name]={"vertices_inside_body":int(sum(inside(x) for x in vv)),"total_vertices":len(vv)}
 return {"body_source_IoU_side_front":ious,"full_source_IoU_side_front":full,"rest_attachment":attach,"note":"Actual closed body-only silhouette relative to conservative source body clips and exact rest wing/tail/bill intersection; concealed wing underside inferred, not continuous collision or visual approval."}
if __name__=="__main__":print(json.dumps(check(sys.argv[1],sys.argv[2],sys.argv[3])))


import json,struct,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from birds import peafowl_family_source as common
def check(model,source,profile):
 d=json.loads(Path(profile).read_text())["profiles"]["peafowl"];original=common.views(Path(source),d);v=common.cropped(original,d)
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
   fy=v[1][1].shape[0]-1-P[:,1]/fs
   true[int(round((d["side_core_bottom_y"]-v[0][2][1])*v[1][1].shape[0]/v[0][1].shape[0]))+2:]=False
   xy=np.c_[d["front_center_x"]+P[:,0]/fs-x,fy]
  im=Image.new("1",(m.shape[1],m.shape[0]));dr=ImageDraw.Draw(im)
  for tr in T:dr.polygon([tuple(xy[k]) for k in tr],fill=1)
  pred=np.asarray(im);ious.append(float(np.logical_and(pred,true).sum()/np.logical_or(pred,true).sum()))
 full=[]
 for i,(rgb,m,box,count) in enumerate(original[:2]):
  x,y,_,_=box;im=Image.new("1",(m.shape[1],m.shape[0]));dr=ImageDraw.Draw(im)
  for part in ps:
   pp=read(part["attributes"]["POSITION"]).astype(float);tt=read(part["indices"]).reshape(-1,3)
   xy=np.c_[d["side_origin_x"]-pp[:,2]/ss-x,ground-pp[:,1]/ss-y] if i==0 else np.c_[d["front_center_x"]+pp[:,0]/fs-x,original[1][1].shape[0]-1-pp[:,1]/fs]
   for tri in tt:dr.polygon([tuple(xy[k]) for k in tri],fill=1)
  pred=np.asarray(im);full.append(float(np.logical_and(pred,m).sum()/np.logical_or(pred,m).sum()))
 # Actual dorsal folded-train projection in measured valid train source crop.
 dv=original[2];x0,y0,_,_=dv[2];orig=dv[1];train=ps[-1];Q=read(train["attributes"]["POSITION"]).astype(float);U=read(train["indices"]).reshape(-1,3)
 sx=d["side_origin_x"]-Q[:,2]/ss;dx=np.interp(sx,d["train_side_x"],d["dorsal_train_x"]);scale=(d["train_side_x"][1]-d["train_side_x"][0])*ss/(d["dorsal_train_x"][1]-d["dorsal_train_x"][0])
 mid=[]
 for xx in dx:
  ys=np.flatnonzero(orig[:,int(np.clip(round(xx-x0),0,orig.shape[1]-1))])+y0;mid.append(float((ys[0]+ys[-1])*.5))
 xy=np.c_[dx-x0,np.array(mid)+Q[:,0]/scale-y0];im=Image.new("1",(orig.shape[1],orig.shape[0]));dr=ImageDraw.Draw(im)
 for tri in U:dr.polygon([tuple(xy[k]) for k in tri],fill=1)
 target=orig.copy();target[:,:int(d["dorsal_train_x"][0]-x0)]=False;target[:,int(d["dorsal_train_x"][1]-x0)+1:]=False;pred=np.asarray(im)
 dorsal=float(np.logical_and(pred,target).sum()/np.logical_or(pred,target).sum())
 # Actual wing and tail exact rest containment. Separate intentional overlaps,
 # no assertion of closed printable whole bird.
 tr=P[T];ax,ay,az=tr[:,0,:].T;by,bz=(tr[:,1,:]-tr[:,0,:])[:,1:].T;cy,cz=(tr[:,2,:]-tr[:,0,:])[:,1:].T;det=by*cz-bz*cy;valid=abs(det)>1e-14;D=np.where(valid,det,1)
 def inside(p):
  yy=p[1]-ay+1e-9;zz=p[2]-az+2e-9;aa=(yy*cz-zz*cy)/D;bb=(by*zz-bz*yy)/D;xx=ax+aa*(tr[:,1,0]-ax)+bb*(tr[:,2,0]-ax)
  return np.count_nonzero(valid&(aa>=0)&(bb>=0)&(aa+bb<=1)&(xx>p[0]+1e-10))%2==1
 attach={}
 for name,p in [("train",ps[-1]),*[(f"crest_shaft_{i+1}",ps[-15+2*i]) for i in range(7)]]:
  vv=read(p["attributes"]["POSITION"]).astype(float);attach[name]={"vertices_inside_body":int(sum(inside(x) for x in vv)),"total_vertices":len(vv)}
 return {"body_source_IoU_side_front":ious,"full_source_IoU_side_front":full,"dorsal_train_IoU":dorsal,"rest_attachment":attach,"note":"Actual closed body-only silhouette relative to conservative source body clips and exact rest train/representative crest shaft intersection; hidden feather underside inferred, not continuous collision or visual approval."}
if __name__=="__main__":print(json.dumps(check(sys.argv[1],sys.argv[2],sys.argv[3])))

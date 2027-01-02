import sys,struct,hashlib,json,pathlib
import numpy as np
from arap_landmarks import prepare,solve
PIN="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8"
src=pathlib.Path(sys.argv[1]);raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()==PIN
n,_=struct.unpack_from("<II",raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];p=j["meshes"][6]["primitives"][0];assert j["meshes"][6]["name"]=="CC0 fitted head"
def get(i):
 a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]];dt={5126:"<f4",5121:"u1",5123:"<u2",5125:"<u4"}[a["componentType"]];c={"VEC2":2,"VEC3":3,"VEC4":4,"SCALAR":1}[a["type"]]
 return np.frombuffer(b,dt,count=a["count"]*c,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,c)
a=p["attributes"];V=get(a["POSITION"]);F=get(p["indices"]).reshape(-1,3);uv=get(a["TEXCOORD_0"]);jw=get(a["JOINTS_0"]);w=get(a["WEIGHTS_0"])
q,first,inv,f,ed,ct,nc,lab,normal=prepare(V,F,jw,w);assert nc==3
px=np.column_stack([325+q[:,0]*333,610-q[:,1]*333,q[:,2]*333]);handles={};landmarks=[]
for c in [1,2]:
 ids=np.flatnonzero(lab==c);center=px[ids].mean(0);dy=(center[1]-60)/333
 for i in ids:
  t=q[i].copy();t[1]+=dy;handles[int(first[i])]=t
 landmarks.append({"name":"eye_globe_"+str(c),"source_measured_center_px":center.tolist(),"target_y_px":60,"translation_m":float(dy)})
ids=np.flatnonzero(lab==0)
for name,x,y,z,tx,ty in [("left_eye_skin",312,58,25,312,60),("right_eye_skin",338,58,25,338,60),("mouth_mid",325,88,30,325,85)]:
 k=ids[np.argmin(np.sum((px[ids]-[x,y,z])**2,axis=1))]
 t=q[k].copy();t[0]+=(tx-px[k,0])/333;t[1]+=(px[k,1]-ty)/333
 handles[int(first[k])]=t;landmarks.append({"name":name,"vertex_original_index":int(first[k]),"measured_xyz_px":px[k].tolist(),"target_xy_px":[tx,ty]})
locked=np.flatnonzero((610-V[:,1]*333)>=108).tolist()
try:
 U,r=solve(V,F,uv,jw,w,handles,locked,max_iter=40)
 r.update(asset_sha256=PIN,landmarks=landmarks,source_art_sha256="a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6",scope="numeric only; no candidate GLB or visual approval; owner rejects previous face quality")
except ValueError as e:
 r={"status":"HOLD_REJECTED_GEOMETRY","reason":str(e),"asset_sha256":PIN,"landmarks":landmarks,"visual_approval":False,"game_registration":False}
print(json.dumps(r,indent=2))


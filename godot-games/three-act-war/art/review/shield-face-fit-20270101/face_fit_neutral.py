import sys,hashlib,struct,json,copy,io,pathlib,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,map_coordinates,binary_erosion
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda b:hashlib.sha256(b).hexdigest()
inp,source,xatlas,out=map(pathlib.Path,sys.argv[1:5])
PIN="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8"
SRC="a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6"
XAT="e958738386f8f9f1066dc9b14fb33a43358c7b3641542ae6e420fabf259459ab"
raw=inp.read_bytes();assert sha(raw)==PIN and sha(source.read_bytes())==SRC and sha(xatlas.read_bytes())==XAT and not out.exists()
n,_=struct.unpack_from("<II",raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];origj=copy.deepcopy(j);buf=bytearray(b)
p=j["meshes"][6]["primitives"][0];assert j["meshes"][6]["name"]=="CC0 fitted head"
def acc(i):
 a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]];dt=np.dtype({5126:"<f4",5121:"u1",5123:"<u2",5125:"<u4"}[a["componentType"]]);cols={"VEC2":2,"VEC3":3,"VEC4":4,"SCALAR":1}[a["type"]]
 return np.frombuffer(b,dt,count=a["count"]*cols,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,cols)
attrs=copy.deepcopy(p["attributes"]);old=acc(attrs["POSITION"]);on=acc(attrs["NORMAL"]);oi=acc(p["indices"]).reshape(-1,3)
q,inv=np.unique(np.round(old,6),axis=0,return_inverse=True);f=inv[oi];e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),len(q))),directed=False);lab=lab[inv];assert nc==3
# Source-front eyes (312,60)/(338,60), nose (324,74), mouth (325,85), chin (325,107).
# Profile ear (746,70), nose (803,74), mouth (796,85), chin (794,104).
x=old[:,0].astype(float)*333;y=610-old[:,1].astype(float)*333;d=old[:,2].astype(float)*333
yy=np.interp(y,[11,40,48,55,60,68,74,82,88,95,103,110,120.85],[11,40,49,57,62,69,74,82,85,95,104,110,120.85])
rear=np.interp(y,[11,20,30,40,55,70,85,95,105,110,121],[0,5,13,19,21,20,15,8,2,0,0])
ear=np.exp(-((y-69)/13)**2)*np.clip((np.abs(x)-22)/14,0,1)**1.6
dd=d-rear*np.clip(-d/30,0,1)**1.25-11*ear-.8*(lab!=0)
jaw=np.exp(-((y-91)/9)**2)*np.clip((np.abs(x)-13)/18,0,1);xx=x*(1+.045*jaw)
pos=np.column_stack([xx/333,(610-yy)/333,dd/333]).astype("<f4");delta=np.linalg.norm(pos-old,axis=1);assert delta.max()<.10
N=np.zeros_like(pos,dtype=float);tr=pos[oi];cn=np.cross(tr[:,1]-tr[:,0],tr[:,2]-tr[:,0])
for k in range(3):np.add.at(N,oi[:,k],cn)
_,gr=np.unique(np.round(np.column_stack([old,on]),5),axis=0,return_inverse=True);s=np.zeros((gr.max()+1,3));np.add.at(s,gr,N);N=s[gr];length=np.linalg.norm(N,axis=1);N[length<1e-12]=on[length<1e-12];N=(N/np.linalg.norm(N,axis=1)[:,None]).astype("<f4")
base=out.parent;uat=base/"face.uvat";xat=base/"face.xat"
uat.write_bytes(b"UVAT"+struct.pack("<II",len(pos),len(oi))+pos.tobytes()+N.tobytes()+oi.astype("<u4").tobytes()+np.zeros(len(oi),"<u4").tobytes())
print(subprocess.check_output([str(xatlas.resolve()),str(uat),str(xat)],text=True).strip())
v=xat.read_bytes();assert v[:4]==b"XAT1";W,H,charts,nv,ni,ac=struct.unpack_from("<6I",v,4);assert ac==1 and ni==oi.size
r=np.frombuffer(v,dtype=np.dtype([("xref","<u4"),("atlas","<u4"),("chart","<u4"),("uv","<f4",(2,))]),count=nv,offset=32);xr=r["xref"];uv=r["uv"];idx=np.frombuffer(v,"<u4",count=ni,offset=32+20*nv).reshape(-1,3);assert np.array_equal(xr[idx],oi)
# Trace visible original source only, exclude background; nearest source padding.
A=np.asarray(Image.open(source).convert("RGB"),dtype=float)
polys=[[(283,49),(289,30),(301,20),(312,21),(304,15),(323,16),(328,10),(341,15),(348,22),(355,22),(361,34),(361,52),(357,61),(361,63),(360,75),(356,83),(350,85),(350,96),(344,103),(333,108),(317,107),(306,102),(299,95),(296,85),(292,84),(287,78),(286,67),(291,62),(289,55)],
[(708,57),(714,42),(726,29),(742,21),(736,17),(755,15),(767,18),(766,10),(782,17),(795,24),(795,14),(802,24),(805,36),(802,43),(791,47),(797,55),(798,61),(795,65),(798,69),(803,74),(801,77),(795,78),(797,83),(799,89),(798,95),(797,103),(789,108),(777,108),(766,104),(754,99),(743,96),(729,95),(721,84),(715,74),(710,66)],
[(1179,46),(1183,29),(1192,20),(1205,14),(1213,10),(1224,16),(1235,14),(1247,21),(1256,35),(1260,52),(1255,62),(1254,76),(1249,88),(1247,99),(1191,99),(1188,85),(1181,74),(1179,63)]]
sources=[];mask_counts=[]
for poly in polys:
 m=Image.new("1",(1536,1024));ImageDraw.Draw(m).polygon(poly,fill=1);mask=binary_erosion(np.asarray(m),iterations=1);mask_counts.append(int(mask.sum()));_,ix=distance_transform_edt(~mask,return_indices=True);sources.append(A[ix[0],ix[1]].astype(np.float32))
def color(P,n,eye):
 xp=P[:,0]*333+325;yp=610-P[:,1]*333;dp=P[:,2]*333
 def samp(a,u,v):return np.stack([map_coordinates(a[:,:,k],[v,u],order=1,mode="nearest",prefilter=False) for k in range(3)],1)
 cf=samp(sources[0],xp,yp);cb=samp(sources[2],1218-(xp-325),yp);cs=samp(sources[1],768+dp,yp)
 # Do not mirror visible scar onto opposite cheek; neutral side skin sampled.
 # Do not project the profile eye, brow, mouth or scar onto the temple:
 # the actual paired eye globes and front source own all frontal features.
 # Use only neutral source cheek/forehead/jaw samples for lateral skin.
 z=(yp>45)&(yp<98)&(dp>3)
 if z.any():
  sy=np.where(yp[z]<57,49,np.where(yp[z]>88,92,70))
  sx=np.where(yp[z]>88,779,771)
  cs[z]=samp(sources[1],sx,sy)
 wf=np.maximum(n[:,2],0)**3;wb=np.maximum(-n[:,2],0)**3;ws=np.abs(n[:,0])**3
 wf[eye]=1;wb[eye]=0;ws[eye]=0
 w=wf+wb+ws;z=w<1e-6;wf[z]=1;w[z]=1
 return (cf*wf[:,None]+cb*wb[:,None]+cs*ws[:,None])/w[:,None]
atlas=np.zeros((H,W,3),np.uint8);filled=np.zeros((H,W),bool)
for t in idx:
 a=uv[t]*[W,H];mn=np.maximum(np.floor(a.min(0)).astype(int),0);mx=np.minimum(np.ceil(a.max(0)).astype(int),[W-1,H-1]);Y,X=np.mgrid[mn[1]:mx[1]+1,mn[0]:mx[0]+1];pts=np.column_stack([X.ravel()+.5,Y.ravel()+.5]);M=np.column_stack([a[1]-a[0],a[2]-a[0]])
 if abs(np.linalg.det(M))<1e-8:continue
 w12=(pts-a[0])@np.linalg.inv(M).T;w=np.column_stack([1-w12.sum(1),w12]);ok=np.all(w>=-1e-5,axis=1)
 if not ok.any():continue
 w=w[ok];q=pts[ok].astype(int);P=w@pos[xr[t]];n=w@N[xr[t]];n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-8);eye=np.full(len(P),bool(np.all(lab[xr[t]]!=0)))
 atlas[q[:,1],q[:,0]]=np.uint8(np.clip(color(P,n,eye),0,255));filled[q[:,1],q[:,0]]=True
assert filled.sum()>1000;dist,ix=distance_transform_edt(~filled,return_indices=True);pad=dist<=5;atlas[pad]=atlas[ix[0][pad],ix[1][pad]]
img=Image.fromarray(atlas);img.save(base/"face_source_atlas.png");mem=io.BytesIO();img.save(mem,format="PNG")
def append(data,target=None):
 while len(buf)%4:buf.append(0)
 v={"buffer":0,"byteOffset":len(buf),"byteLength":len(data)}
 if target:v["target"]=target
 j["bufferViews"].append(v);buf.extend(data);return len(j["bufferViews"])-1
def replace(old,values,target):
 a=copy.deepcopy(j["accessors"][old]);a["bufferView"]=append(values.tobytes(),target);a.pop("byteOffset",None);a["count"]=len(values)
 if "min" in a:a["min"]=values.min(0).tolist()
 if "max" in a:a["max"]=values.max(0).tolist()
 j["accessors"].append(a);return len(j["accessors"])-1
data={"POSITION":pos[xr],"NORMAL":N[xr],"TEXCOORD_0":uv.astype("<f4"),"JOINTS_0":acc(attrs["JOINTS_0"])[xr],"WEIGHTS_0":acc(attrs["WEIGHTS_0"])[xr]}
for k,v0 in data.items():p["attributes"][k]=replace(attrs[k],v0,34962)
dt=acc(p["indices"]).dtype;assert nv<=np.iinfo(dt).max;p["indices"]=replace(p["indices"],idx.reshape(-1,1).astype(dt),34963)
iv=append(mem.getvalue());j["images"].append({"bufferView":iv,"mimeType":"image/png","name":"shield_face_source_aligned"});t=copy.deepcopy(j["textures"][0]);t["source"]=len(j["images"])-1;j["textures"].append(t)
m=copy.deepcopy(j["materials"][0]);m["name"]="Source fitted shield face review";m["pbrMetallicRoughness"]["baseColorTexture"]["index"]=len(j["textures"])-1;j["materials"].append(m);p["material"]=len(j["materials"])-1
assert bytes(buf[:len(b)])==b and j["animations"]==origj["animations"] and j["nodes"]==origj["nodes"] and j["skins"]==origj["skins"]
assert all(a==c for i,(a,c) in enumerate(zip(j["meshes"],origj["meshes"])) if i!=6)
while len(buf)%4:buf.append(0)
j["buffers"][0]["byteLength"]=len(buf);js=json.dumps(j,separators=(",",":"),ensure_ascii=False).encode();js+=b" "*((-len(js))%4)
out.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(js)+len(buf))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\x00")+buf)
r={"status":"HOLD_VISUAL_REVIEW","original_sha":PIN,"source_sha":SRC,"output_sha":sha(out.read_bytes()),"head_triangles":len(idx),"old_head_vertices":len(old),"new_head_vertices":nv,"head_geometry_changed":int(sum(delta>1e-7)),"max_displacement_m":float(delta.max()),"body_meshes_unchanged":30,"original_binary_prefix_exact":True,"nodes_skin_animation_exact":True,"atlas_size":[W,H],"atlas_occupied_pixels":int(filled.sum()),"xatlas_charts":charts,"source_mask_pixels":mask_counts,"source_only":True,"visual_approval":False,"game_registration":False};(base/"face_fit_receipt.json").write_text(json.dumps(r,indent=2));print(r)

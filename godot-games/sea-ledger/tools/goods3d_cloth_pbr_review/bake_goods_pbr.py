#!/usr/bin/env python3
"""Optional exact-source cloth PBR atlas for reviewed goods; appends maps/tangents only.
Usage: python bake_goods_pbr.py original.glb one_cloth.webp one_cloth_n.webp candidate.glb
Requires numpy, scipy, Pillow. No inference model, new raster photo, geometry or gameplay edits.
"""
import sys, json, struct, hashlib, io, copy
from pathlib import Path
import numpy as np
from scipy.ndimage import distance_transform_edt
from PIL import Image
src, photo_path, normal_path, out = map(Path,sys.argv[1:5])
# Explicit approved-profile source guard. Other goods need separate source/UV/anatomy review.
SHA='5940a04ab1f2bf9c447ca905b9d3f0be9ecc8e1a31acd4ab970c338304a6725e'
PHOTO='51c75d1f64c01ce4e5b5cb14a130fb55b24f4141d6346d8717c2d6d6e6f2205f'
NORMAL='3ceae5b790657024d58ccf5c651675e98b04c2345f6378cde0e6b4180f0e4ec5'
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(src)==SHA and sha(photo_path)==PHOTO and sha(normal_path)==NORMAL
res=512; tiles=3.0; strength=5.5
raw=src.read_bytes();magic,ver,total=struct.unpack_from('<4sII',raw);assert magic==b'glTF' and ver==2 and total==len(raw)
jl=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+jl]);original=copy.deepcopy(g)
bl,btype=struct.unpack_from('<I4s',raw,20+jl);assert btype==b'BIN\0'
oldbin=raw[28+jl:28+jl+bl];buffer=bytearray(oldbin)
assert len(g['buffers'])==len(g['meshes'])==len(g['materials'])==len(g['images'])==len(g['textures'])==1
prim=g['meshes'][0]['primitives'][0]
assert set(prim['attributes'])=={'POSITION','NORMAL','TEXCOORD_0'} and prim['material']==0
assert 'normalTexture' not in g['materials'][0] and 'metallicRoughnessTexture' not in g['materials'][0]['pbrMetallicRoughness']
def get(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
 assert not v.get('byteStride');return np.frombuffer(oldbin,dt,count=a['count']*k,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k).copy()
V=get(prim['attributes']['POSITION']).astype('float64');N=get(prim['attributes']['NORMAL']).astype('float64');U=get(prim['attributes']['TEXCOORD_0']).astype('float64');F=get(prim['indices']).reshape(-1,3).astype('int64')
assert len(V)==5593 and len(F)==10000 and np.all(np.isfinite(V))
def norm(a):return a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-12)
invalid_source_normal=np.linalg.norm(N,axis=1)<.9
assert int(invalid_source_normal.sum())==6
source_normals=N.copy()
for k in np.flatnonzero(invalid_source_normal):
 faces=F[np.any(F==k,axis=1)]
 neighbors=np.unique(faces.ravel());neighbors=neighbors[~invalid_source_normal[neighbors]]
 assert len(neighbors)>=2
 # Use the exact neighboring source normals; no generated geometry or new normal style.
 candidate=norm(N[neighbors].sum(axis=0))
 assert np.linalg.norm(candidate)>.99
 N[k]=candidate
repaired_normals=N.astype('<f4')
assert np.array_equal(repaired_normals[~invalid_source_normal],source_normals[~invalid_source_normal].astype('<f4'))
N=norm(N)
P=V[F];Q=U[F];e1=P[:,1]-P[:,0];e2=P[:,2]-P[:,0];d1=Q[:,1]-Q[:,0];d2=Q[:,2]-Q[:,0]
det=d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0];assert np.min(np.abs(det))>1e-12
area=np.linalg.norm(np.cross(e1,e2),axis=1)
t=(e1*d2[:,1,None]-e2*d1[:,1,None])/det[:,None]
b=(e2*d1[:,0,None]-e1*d2[:,0,None])/det[:,None]
ta=np.zeros_like(V);ba=np.zeros_like(V)
for k in range(3):
 np.add.at(ta,F[:,k],norm(t)*area[:,None]);np.add.at(ba,F[:,k],norm(b)*area[:,None])
T=norm(ta-N*np.sum(ta*N,axis=1,keepdims=True))
assert np.min(np.linalg.norm(T,axis=1))>.999
sign=np.where(np.sum(np.cross(N,T)*ba,axis=1)>=0,1.,-1.)
tangent=np.column_stack((T,sign)).astype('<f4')
assert np.max(np.abs(np.sum(N*T,axis=1)))<1e-9
# Island handedness consistency: explicit tangent basis used by actual GLB runtime.
mixed_handed=sign[F].min(1)!=sign[F].max(1)
neutral_faces=mixed_handed | invalid_source_normal[F].any(1)
assert int(neutral_faces.sum())<=20 # source-pinned small UV/normal anomalies; do not invent corrected geometry
neutral_texels=0
# Bake real tiled texture in object coordinates to avoid atlas UV density discontinuities.
# The source cloth normal contributes projected directional slopes, not an invented photo.
# Resample real maps first to avoid extreme high-frequency alias at 512 atlas size.
photo=np.asarray(Image.open(photo_path).convert('RGB').resize((192,192),Image.Resampling.LANCZOS),dtype='float64')/255.
normal=np.asarray(Image.open(normal_path).convert('RGB').resize((192,192),Image.Resampling.LANCZOS),dtype='float64')/127.5-1.
normal=norm(normal)
def sample(a,uv):
 h,w=a.shape[:2];p=(uv%1)*[w,h]-.5;x=np.floor(p[:,0]).astype(int);y=np.floor(p[:,1]).astype(int);u=p[:,0]-x;v=p[:,1]-y
 return (a[y%h,x%w]*(1-u[:,None])*(1-v[:,None])+a[y%h,(x+1)%w]*u[:,None]*(1-v[:,None])+a[(y+1)%h,x%w]*(1-u[:,None])*v[:,None]+a[(y+1)%h,(x+1)%w]*u[:,None]*v[:,None])
scale=tiles/max(np.ptp(V,axis=0));nmap=np.zeros((res,res,3),dtype='float32');nmap[:]=[0,0,1];rough=np.full((res,res),.97,dtype='float32');owner=np.full((res,res),-1,dtype='int32')
overlap=0;uv_degenerate=0
for i,f in enumerate(F):
 q=Q[i]*res-.5;lo=np.maximum(np.floor(q.min(0)).astype(int),0);hi=np.minimum(np.ceil(q.max(0)).astype(int),res-1)
 if np.any(hi<lo):continue
 x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1));xy=np.column_stack((x.ravel(),y.ravel()))
 mat=np.stack((q[1]-q[0],q[2]-q[0]),axis=1);dd=np.linalg.det(mat)
 if abs(dd)<1e-10:uv_degenerate+=1;continue
 w12=(xy-q[0])@np.linalg.inv(mat).T;w=np.column_stack((1.-w12.sum(1),w12));inside=(w>=-1e-8).all(1);w=w[inside];xy=xy[inside]
 if not len(xy):continue
 xx,yy=xy.T;prior=owner[yy,xx];overlap+=int((prior>=0).sum())
 keep=prior<0;w=w[keep];xx=xx[keep];yy=yy[keep]
 if not len(xx):continue
 pos=w@V[f];nv=norm(w@N[f]);tv=w@T[f];tv=norm(tv-nv*np.sum(tv*nv,axis=1,keepdims=True));bv=np.cross(nv,tv)*sign[f[0]]
 weight=np.abs(nv)**4;weight/=weight.sum(1,keepdims=True)
 perturb=np.zeros_like(pos);lum=np.zeros(len(pos))
 for ax,axes in enumerate([(1,2),(0,2),(0,1)]):
  tex=pos[:,axes]*scale+np.array([.117*ax,.193*ax]);nm=sample(normal,tex)
  slopes=np.clip(nm[:,:2]/np.maximum(nm[:,2,None],.35),-.6,.6)
  perturb[:,axes[0]]+=slopes[:,0]*weight[:,ax]
  perturb[:,axes[1]]+=slopes[:,1]*weight[:,ax]
  lum+=(sample(photo,tex)@np.array([.299,.587,.114]))*weight[:,ax]
 # Tangential projection and explicit UV tangent frame.
 perturb-=nv*np.sum(perturb*nv,axis=1,keepdims=True);world=norm(nv+strength*perturb)
 detail=norm(np.column_stack((np.sum(world*tv,1),np.sum(world*bv,1),np.sum(world*nv,1))))
 if neutral_faces[i]:
  detail[:]=[0,0,1];neutral_texels+=len(xx) # disable micro normal on ambiguous tangent triangles
 nmap[yy,xx]=detail;rough[yy,xx]=np.clip(.91+(lum-.725)*.62,.80,.98);owner[yy,xx]=i
covered=owner>=0;assert covered.mean()>.35 and overlap<res*res*.001
# Fill padding from nearest rendered texel only, preserving valid samples and reducing island-edge mip bleed.
distance,nearest=distance_transform_edt(~covered,return_indices=True);pad=(~covered)&(distance<=8)
nmap[pad]=nmap[tuple(nearest[:,pad])];rough[pad]=rough[tuple(nearest[:,pad])]
assert np.isfinite(nmap).all() and nmap[:,:,2].min()>.8
normal_img=Image.fromarray(np.round(np.clip(nmap*.5+.5,0,1)*255).astype('uint8'),'RGB')
orm=np.zeros((res,res,3),dtype='uint8');orm[:,:,0]=255;orm[:,:,1]=np.round(rough*255).astype('uint8');orm[:,:,2]=0
rough_img=Image.fromarray(orm,'RGB')
def append(payload,target=None):
 while len(buffer)%4:buffer.append(0)
 off=len(buffer);buffer.extend(payload);v=len(g['bufferViews']);item={'buffer':0,'byteOffset':off,'byteLength':len(payload)}
 if target:item['target']=target
 g['bufferViews'].append(item);return v
tview=append(tangent.tobytes(),34962);tacc=len(g['accessors']);g['accessors'].append({'bufferView':tview,'componentType':5126,'count':len(tangent),'type':'VEC4'});prim['attributes']['TANGENT']=tacc
nview=append(repaired_normals.tobytes(),34962);nacc=len(g['accessors']);g['accessors'].append({'bufferView':nview,'componentType':5126,'count':len(repaired_normals),'type':'VEC3'});prim['attributes']['NORMAL']=nacc
def add_image(img):
 f=io.BytesIO();img.save(f,'PNG',compress_level=7);payload=f.getvalue()
 vi=append(payload);ii=len(g['images']);g['images'].append({'bufferView':vi,'mimeType':'image/png'})
 ti=len(g['textures']);g['textures'].append({'source':ii});return ti,len(payload)
ni,nb=add_image(normal_img);ri,rb=add_image(rough_img)
g['materials'][0]['normalTexture']={'index':ni,'scale':1.0}
g['materials'][0]['pbrMetallicRoughness']['roughnessFactor']=1.0
g['materials'][0]['pbrMetallicRoughness']['metallicRoughnessTexture']={'index':ri}
# Exact original buffer, image, accessors, geometry and transform data preserved.
assert bytes(buffer[:len(oldbin)])==oldbin and g['images'][0]==original['images'][0] and g['textures'][0]==original['textures'][0] and g['nodes']==original['nodes'] and g['scenes']==original['scenes']
assert g['accessors'][:len(original['accessors'])]==original['accessors'] and g['bufferViews'][:len(original['bufferViews'])]==original['bufferViews']
assert {k:v for k,v in prim['attributes'].items() if k not in ('TANGENT','NORMAL')}=={k:v for k,v in original['meshes'][0]['primitives'][0]['attributes'].items() if k!='NORMAL'}
assert prim['indices']==original['meshes'][0]['primitives'][0]['indices']
while len(buffer)%4:buffer.append(0)
g['buffers'][0]['byteLength']=len(buffer);jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4)
blob=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(buffer))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buffer),b'BIN\0')+buffer
out.write_bytes(blob);normal_img.save('cloth_detail_normal.png');rough_img.save('cloth_detail_orm.png')
z=nmap[covered,2];report=dict(profile='cloth',source_sha256=SHA,source_photo_sha256=PHOTO,source_normal_sha256=NORMAL,candidate_sha256=hashlib.sha256(blob).hexdigest(),source_bytes=len(raw),candidate_bytes=len(blob),triangles_before=len(F),triangles_after=len(F),vertices_before=len(V),vertices_after=len(V),new_tangent_count=len(tangent),uv_overlap_pixels=overlap,uv_degenerate_triangles=uv_degenerate,mixed_handed_triangles=int(mixed_handed.sum()),invalid_source_normals=int(invalid_source_normal.sum()),neutral_triangles=int(neutral_faces.sum()),neutral_tangent_texels=neutral_texels,covered_texels=int(covered.sum()),padding_texels=int(pad.sum()),atlas_size=res,normal_png_bytes=nb,orm_png_bytes=rb,normal_z_min=float(z.min()),normal_tilt_p95_deg=float(np.percentile(np.degrees(np.arccos(np.clip(z,-1,1))),95)),roughness_min=float(rough[covered].min()),roughness_max=float(rough[covered].max()),roughness_mean=float(rough[covered].mean()),base_albedo_exact=True,old_positions_indices_uv_exact=True,valid_normal_values_exact=True,repaired_zero_normals=int(invalid_source_normal.sum()),source_buffer_prefix_exact=True,repeat_tiles=tiles,normal_strength=strength)
Path('receipt.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))

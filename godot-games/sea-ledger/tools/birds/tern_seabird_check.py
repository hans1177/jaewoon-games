#!/usr/bin/env python3
"""Independent actual candidate measures, not render/biological/placement approval."""
import json,struct
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from birds.tern_seabird_source import views
def readglb(path):
 data=Path(path).read_bytes();n,_=struct.unpack_from('<II',data,12);d=json.loads(data[20:20+n]);raw=data[28+n:]
 def acc(i):
  a=d['accessors'][i];b=d['bufferViews'][a['bufferView']];return np.frombuffer(raw,dtype={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']],offset=b.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 return d,acc
def raster(pts,tri,shape):
 im=Image.new("L",(shape[1],shape[0]));dr=ImageDraw.Draw(im)
 for t in tri:dr.polygon([tuple(z) for z in pts[t]],fill=255)
 return np.array(im)>0
def iou(a,b):return float(np.count_nonzero(a&b)/max(1,np.count_nonzero(a|b)))
def inside_count(points,body,tri):
 # Möller-Trumbore parity, oblique ray avoids shared-edge alignment.
 a,b,c=body[tri].transpose((1,0,2));e1=b-a;e2=c-a;direction=np.array([1.,.123457,.06789])
 h=np.cross(direction,e2);det=np.einsum('ij,ij->i',e1,h);valid=abs(det)>1e-12
 h=h[valid];a=a[valid];e1=e1[valid];e2=e2[valid];iv=1/det[valid]
 count=0
 for x in points:
  delta=x-a;u=np.einsum('ij,ij->i',delta,h)*iv;q=np.cross(delta,e1);v=q@direction*iv;t=np.einsum('ij,ij->i',e2,q)*iv
  count+=int(np.count_nonzero((u>0)&(v>0)&(u+v<1)&(t>1e-7))%2)
 return count
def measure(path,ref,profile):
 p=json.loads(Path(profile).read_text())['profiles']['tern'];v=views(Path(ref),p)
 ss=p['authoring_height_m']/(v[0][1].shape[0]-1);fs=p['authoring_height_m']/(v[1][1].shape[0]-1);ground=v[0][2][3]-1;origin=p['side_origin_x'];front=p['front_center_x']
 d,acc=readglb(path);parts=d['meshes'][0]['primitives'];s,f,dorsal=v;ms=[];mf=[];fault=[0,0,0,0];geometry=[];source_plate_iou=[]
 for part in parts:
  xyz=acc(part['attributes']['POSITION']).astype(float);n=acc(part['attributes']['NORMAL']);tri=acc(part['indices']).reshape(-1,3);geometry.append((xyz,tri))
  rp=np.rint(xyz*1e7).astype(np.int64);_,inv=np.unique(rp,axis=0,return_inverse=True);t=inv[tri]
  ed=np.sort(np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]])),axis=1);_,counts=np.unique(ed,axis=0,return_counts=True)
  fault[0]+=int(sum(counts==1));fault[1]+=int(sum(counts>2));fault[2]+=int(sum(np.linalg.norm(np.cross(xyz[tri[:,1]]-xyz[tri[:,0]],xyz[tri[:,2]]-xyz[tri[:,0]]),axis=1)<1e-11));fault[3]+=int(sum(~np.isfinite(n).all(axis=1)|(np.linalg.norm(n,axis=1)<.5)))
  ms.append(raster(np.stack((origin-xyz[:,2]/ss-s[2][0],ground-xyz[:,1]/ss-s[2][1]),axis=1),tri,s[1].shape))
  mf.append(raster(np.stack((front+xyz[:,0]/fs-f[2][0],f[1].shape[0]-1-xyz[:,1]/fs),axis=1),tri,f[1].shape))
 if len(parts)!=30:raise ValueError("unexpected source part count")
 boxes=[p['dorsal_wings'][lab]['box'] for lab in ('L','R')]+[q['box'] for q in p['forked_tail']]
 for part,box in zip(parts[-4:],boxes):
  tri=acc(part['indices']).reshape(-1,3);uv=acc(part['attributes']['TEXCOORD_0'])*np.array([dorsal[1].shape[1]-1,dorsal[1].shape[0]-1])
  expected=np.zeros_like(dorsal[1]);x0,y0,x1,y1=box;dx,dy,*_=dorsal[2];expected[y0-dy:y1-dy+1,x0-dx:x1-dx+1]=dorsal[1][y0-dy:y1-dy+1,x0-dx:x1-dx+1]
  source_plate_iou.append(iou(raster(uv,tri,dorsal[1].shape),expected))
 body,tri=geometry[0];attachment=[inside_count(np.unique(x,axis=0),body,tri) for x,_ in geometry[-4:]]
 return {"side_iou":iou(np.logical_or.reduce(ms),s[1]),"front_iou":iou(np.logical_or.reduce(mf),f[1]),"welded_topology_faults":fault,"source_plate_uv_iou":source_plate_iou,"rest_plate_vertices_inside_body":attachment,"triangles":sum(len(t) for _,t in geometry),"joints":len(d['skins'][0]['joints']),"clips":[a['name'] for a in d['animations']]}
if __name__=='__main__':
 import sys
 print(json.dumps(measure(*sys.argv[1:4])))

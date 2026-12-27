import struct,json,io,glob
import numpy as np
from PIL import Image,ImageDraw
def load(path):
 b=open(path,'rb').read();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);bin=b[28+n:]
 def ac(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];off=v.get('byteOffset',0)+a.get('byteOffset',0);types={'SCALAR':1,'VEC2':2,'VEC3':3};dim=types[a['type']];dt={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];return np.frombuffer(bin,dtype=dt,count=dim*a['count'],offset=off).reshape((-1,dim))
 v=j['bufferViews'][j['images'][0]['bufferView']];im=Image.open(io.BytesIO(bin[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']])).convert('RGB')
 return b,j,bin,ac(1),ac(2),ac(0).reshape(-1,3),ac(3),np.array(im)
def raster(p,uv,tri,norm,tex,cam,up,size=256):
 cam=np.array(cam,dtype=float);cam/=np.linalg.norm(cam);up=np.array(up,dtype=float);right=np.cross(up,cam);right/=np.linalg.norm(right);up=np.cross(cam,right)
 xy=p@np.stack([right,up],axis=1);span=max(np.ptp(xy,axis=0));xy=(xy-(xy.max(0)+xy.min(0))/2)/span*(size-22)+size/2;xy[:,1]=size-xy[:,1];dep=p@cam;depth=np.full((size,size),-np.inf);out=np.full((size,size,3),37,np.uint8)
 for z in tri:
  pp=xy[z];x0,y0=np.maximum(np.floor(pp.min(0)).astype(int),0);x1,y1=np.minimum(np.ceil(pp.max(0)).astype(int),size-1)
  if x1<x0 or y1<y0:continue
  xx,yy=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5);v=pp[1]-pp[0];w=pp[2]-pp[0];den=v[0]*w[1]-v[1]*w[0]
  if abs(den)<1e-7:continue
  dx=xx-pp[0,0];dy=yy-pp[0,1];a=(dx*w[1]-dy*w[0])/den;b=(v[0]*dy-v[1]*dx)/den;c=1-a-b;dd=c*dep[z[0]]+a*dep[z[1]]+b*dep[z[2]]
  sl=depth[y0:y1+1,x0:x1+1];mask=(a>=0)&(b>=0)&(c>=0)&(dd>sl)
  if not mask.any():continue
  sl[mask]=dd[mask];u=c[mask,None]*uv[z[0]]+a[mask,None]*uv[z[1]]+b[mask,None]*uv[z[2]]
  tx=np.clip((u[:,0]*tex.shape[1]).astype(int),0,tex.shape[1]-1);ty=np.clip((u[:,1]*tex.shape[0]).astype(int),0,tex.shape[0]-1)
  nn=c[mask,None]*norm[z[0]]+a[mask,None]*norm[z[1]]+b[mask,None]*norm[z[2]];light=np.clip(nn@np.array([.30,.85,.43]),0,1)*.4+.6
  out[y0:y1+1,x0:x1+1][mask]=(tex[ty,tx]*light[:,None]).astype(np.uint8)
 return Image.fromarray(out)
if __name__=='__main__':
 views=[((0,1,0),(0,0,-1)),((0,0,1),(0,1,0)),((1,0,0),(0,1,0)),((1,.6,1),(0,1,0))]
 c=Image.new('RGB',(4*256,4*280),(37,37,37));d=ImageDraw.Draw(c)
 for i,f in enumerate(sorted(glob.glob('original/*.glb'))):
  _,_,_,p,uv,tri,norm,tex=load(f)
  for k,(cam,up) in enumerate(views):c.paste(raster(p,uv,tri,norm,tex,cam,up),(k*256,i*280))
  d.text((4,i*280+260),f.split('/')[-1]+' / top,+Z,+X,oblique',fill='white')
 c.save('proof/source_cpu_views.png')

from raster_source import load,raster
import struct,json,io,hashlib,math
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
cases=[
('b_hamburg_aged_beer','p_aged_beer',(128,52),34,'triad'),
('b_osaka_sake','p_sake',(128,68),48,'flower'),
('b_bordeaux_vintage_wine','p_vintage_wine',(69,100),30,'diamond'),
('b_havana_sugar_rum','p_sugar_rum',(128,42),46,'sun'),
('b_bridgetown_sugar_rum','p_sugar_rum',(128,42),46,'rings'),
('b_lisbon_sugar_rum','p_sugar_rum',(128,42),46,'crossed')]
def blob(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def maskshape(kind,size):
 # 4x supersampling of simple fictional burned merchant marks (not authentic seals/flags).
 i=Image.new('L',(256*4,256*4));d=ImageDraw.Draw(i);cx=cy=128*4;r=size*2
 def xy(x,y):return (round(cx+x*r),round(cy+y*r))
 def ln(pts,width=.10):d.line([xy(*q) for q in pts],fill=255,width=max(2,round(r*width)),joint='curve')
 def circle(x,y,rr,width=.10):d.ellipse([xy(x-rr,y-rr),xy(x+rr,y+rr)],outline=255,width=max(2,round(r*width)))
 if kind=='triad':
  for x,y in [(-.38,.24),(.38,.24),(0,-.44)]:ln([(x-.20,y),(x,y-.22),(x+.20,y),(x,y+.22),(x-.20,y)],.14)
 elif kind=='flower':
  for a in range(0,360,72):
   t=math.radians(a);circle(.38*math.cos(t),.38*math.sin(t),.18,.11)
  circle(0,0,.12,.10)
 elif kind=='diamond':
  ln([(-.65,0),(0,-.59),(.65,0),(0,.59),(-.65,0)],.15);ln([(-.28,0),(.28,0)],.14);ln([(0,-.26),(0,.26)],.14)
 elif kind=='sun':
  circle(0,0,.35,.13)
  for a in range(0,360,60):
   t=math.radians(a);ln([(.47*math.cos(t),.47*math.sin(t)),(.72*math.cos(t),.72*math.sin(t))],.14)
 elif kind=='rings':
  circle(-.24,0,.35,.14);circle(.24,0,.35,.14)
 elif kind=='crossed':
  ln([(-.65,-.52),(.65,.52)],.15);ln([(-.65,.52),(.65,-.52)],.15)
  ln([(-.48,0),(0,-.34),(.48,0),(0,.34),(-.48,0)],.12)
 return i.resize((256,256),Image.Resampling.LANCZOS)
def project(p):
 # +X camera; same exact viewport as source inspection
 xy=p@np.array([[0.,0.],[0.,1.],[-1.,0.]])
 span=max(np.ptp(xy,axis=0));xy=(xy-(xy.max(0)+xy.min(0))/2)/span*234+128;xy[:,1]=256-xy[:,1]
 return xy,p[:,0]
def scan(pp,size):
 x0,y0=np.maximum(np.floor(pp.min(0)).astype(int),0);x1,y1=np.minimum(np.ceil(pp.max(0)).astype(int),size-1)
 if x1<x0 or y1<y0:return
 xx,yy=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5);v=pp[1]-pp[0];w=pp[2]-pp[0];den=v[0]*w[1]-v[1]*w[0]
 if abs(den)<1e-7:return
 dx=xx-pp[0,0];dy=yy-pp[0,1];a=(dx*w[1]-dy*w[0])/den;b=(v[0]*dy-v[1]*dx)/den;c=1-a-b
 m=(a>=0)&(b>=0)&(c>=0)
 if m.any():return x0,y0,x1,y1,m,np.stack([c,a,b],axis=-1)
def encode_glb(j,bin):
 jj=json.dumps(j,separators=(',',':')).encode();jj+=b' '*((-len(jj))%4);bin+=b'\0'*((-len(bin))%4)
 return struct.pack('<4sII',b'glTF',2,12+8+len(jj)+8+len(bin))+struct.pack('<I4s',len(jj),b'JSON')+jj+struct.pack('<I4s',len(bin),b'BIN\0')+bin
def mark(src,center,size,kind):
 raw,j,bin,p,uv,tri,norm,tex=load(src)
 xy,dep=project(p);zbuf=np.full((256,256),-np.inf)
 for z in tri:
  q=scan(xy[z],256)
  if q is None:continue
  x0,y0,x1,y1,m,w=q;dd=w@dep[z];sl=zbuf[y0:y1+1,x0:x1+1];sl[m]=np.maximum(sl[m],dd[m])
 sym=maskshape(kind,size);mim=Image.new('L',(256,256));mim.paste(sym,(center[0]-128,center[1]-128));mark=np.array(mim)/255.
 a=np.zeros(tex.shape[:2],np.float32);vis=np.zeros(tex.shape[:2],np.uint8)
 for z in tri:
  q=scan(uv[z]*tex.shape[0],tex.shape[0])
  if q is None:continue
  x0,y0,x1,y1,m,w=q
  ss=w@xy[z];dd=w@dep[z];ix=np.clip(ss[:,:,0].astype(int),0,255);iy=np.clip(ss[:,:,1].astype(int),0,255)
  # Only front-facing visible mesh texels, prohibit marking holes/occluded rear atlas.
  nn=w@norm[z]
  ok=m&(nn[:,:,0]>.30)&(dd>=zbuf[iy,ix]-.025)
  v=vis[y0:y1+1,x0:x1+1];v[m&~ok]|=2;v[ok]|=1
  sl=a[y0:y1+1,x0:x1+1];sl[ok]=np.maximum(sl[ok],mark[iy,ix][ok])
 a[vis==3]=0 # conflicting shared UV texels cannot be safely modified.
 # dark burn mark against existing grain; not flat painted label, do not alter geometry.
 rng=np.random.default_rng(1517)
 a*=.73*(.84+.16*rng.random(a.shape))
 a=np.where((rng.random(a.shape)<.055)&(a>.15),a*.42,a)
 t=np.clip(tex.astype(float)*(1-a[:,:,None]*np.array([.68,.78,.84])),0,255).astype(np.uint8)
 # Replace only image bufferView payload; compact original non-image views preserving bytes.
 im=Image.fromarray(t);bio=io.BytesIO();im.save(bio,format='PNG',optimize=True);new=bio.getvalue()
 oldviews=[dict(v) for v in j['bufferViews']];imgidx=j['images'][0]['bufferView'];newbin=b''
 for idx,v in enumerate(j['bufferViews']):
  newbin+=b'\0'*((-len(newbin))%4);old=oldviews[idx];payload=new if idx==imgidx else bin[old.get('byteOffset',0):old.get('byteOffset',0)+old['byteLength']]
  v['byteOffset']=len(newbin);v['byteLength']=len(payload);newbin+=payload
 j['images'][0]['mimeType']='image/png';j['buffers'][0]['byteLength']=len(newbin)
 for idx,v in enumerate(j['bufferViews']):
  if idx!=imgidx:
   old=oldviews[idx];assert newbin[v['byteOffset']:v['byteOffset']+v['byteLength']]==bin[old.get('byteOffset',0):old.get('byteOffset',0)+old['byteLength']]
 final=encode_glb(j,newbin)
 return final,(p,uv,tri,norm,tex,t),dict(source=src,source_blob=blob(raw),source_bytes=len(raw),output_bytes=len(final),output_blob=blob(final),nonimage_buffer_views_exact=len(j['bufferViews'])-1,changed_texels=int((a>0).sum()),uv_conflict_rejected=int((vis==3).sum()),center=center,mark=kind)
if __name__=='__main__':
 c=Image.new('RGB',(4*256,6*282),(37,37,37));d=ImageDraw.Draw(c);rec=[]
 for i,(name,source,center,size,kind) in enumerate(cases):
  f,arr,r=mark('original/'+source+'.glb',center,size,kind);p,uv,tri,norm,tex,t=arr;Path('final/'+name+'.glb').write_bytes(f);r['id']=name;rec.append(r);print(r,flush=True)
  for k,(cam,up) in enumerate([((1,0,0),(0,1,0)),((1,.6,1),(0,1,0))]):
   for j,tt in enumerate([tex,t]):c.paste(raster(p,uv,tri,norm,tt,cam,up),(k*512+j*256,i*282))
  d.text((3,i*282+260),name+' / exact source vs candidate, +X and oblique',fill='white')
 c.save('proof/brand_cpu_contact.png');Path('proof/receipt.json').write_text(json.dumps(rec,indent=2)+'\n')

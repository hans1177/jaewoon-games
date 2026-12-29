"""Exact-source private garment surface refit. No model/skin geometry change by indexed corner.
Authored procedural cloth only, no new historical rank motifs, no publishing or body-fit claim."""
import argparse, hashlib, io, json, struct, pathlib
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image
SOURCES={'male':'feac3647dd81203e5c925da694c3b1f9f867cdb73898fb8333f945267f1b419b','female':'833126ce9d957a5956b80246657ff4218c46b0a59ab92c2f443627e20fb3259a'}
PARENT={'male':'a691388bd516ef84da304727c5ef17e59c7c3b400a95a4874302ea3a5f79a43a','female':'dadb9e3376c597bcbe96ea216ad3a7883f30b9b874e76fa52d2c086bb3de0665'}
DT={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1',5120:'i1',5122:'<i2'}
DIM={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def sha(b):return hashlib.sha256(b).hexdigest()
def load(b):
 if len(b)<20 or struct.unpack_from('<4sII',b)!=(b'glTF',2,len(b)):raise SystemExit('bad glb header')
 n,t=struct.unpack_from('<I4s',b,12)
 if t!=b'JSON':raise SystemExit('bad JSON')
 j=json.loads(b[20:20+n]); z,typ=struct.unpack_from('<I4s',b,20+n)
 if typ!=b'BIN\0' or 28+n+z!=len(b) or len(j['buffers'])!=1:raise SystemExit('unsupported buffer')
 return j,b[28+n:]
def arr(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt=np.dtype(DT[a['componentType']]);w=DIM[a['type']]
 return np.ndarray((a['count'],w),dt,b,v.get('byteOffset',0)+a.get('byteOffset',0),(v.get('byteStride',dt.itemsize*w),dt.itemsize)).copy()
def role(name):
 n=name.lower()
 if 'hem' in n or 'pleated skirt' in n:return 'hem'
 if 'facing' in n:return 'cuff'
 if 'belt' in n:return 'belt'
 if 'collar' in n or 'seam' in n or 'panel edge' in n:return 'bind'
 if 'sleeve' in n:return 'sleeve'
 return 'body'
def png(a):
 f=io.BytesIO();Image.fromarray(np.uint8(np.clip(a,0,1)*255+.5)).save(f,format='PNG',optimize=True);return f.getvalue()
def jpeg(a):
 f=io.BytesIO();Image.fromarray(np.uint8(np.clip(a,0,1)*255+.5)).save(f,format='JPEG',quality=92,subsampling=0,optimize=True);return f.getvalue()
def cloth_map(role):
 # period-plausible plain woven, unranked trim; relative dye values preserve original color factor.
 H,W=1024,512
 y,x=np.mgrid[0:H,0:W];u=x/W;v=y/H
 rng=np.random.default_rng(1517+sum(map(ord,role)))
 def smooth_noise(s):
  a=gaussian_filter(rng.standard_normal((H,W)),s,mode='wrap');return a/max(a.std(),1e-5)
 broad=np.clip(smooth_noise((44,25)),-2.2,2.2);fine=np.clip(smooth_noise(.8),-2.5,2.5)
 weave=np.cos(2*np.pi*128*u)*.55 + np.cos(2*np.pi*236*v)*.45
 grain=.011*weave+.006*fine
 # modest material tonal drape, not fake displacement. Soft folds are chroma-neutral.
 wave=np.sin(2*np.pi*(u*(12 if role=='hem' else 8)+.08*np.sin(2*np.pi*v)))
 if role in ('body','sleeve','hem'): fade=.018*wave
 else:fade=0
 val=.93+.012*broad+grain+fade
 height=.025*weave+.018*fine
 rough=.82+.025*broad+.018*weave
 def ridge(center,width):
  return np.exp(-.5*((v-center)/width)**2)
 def stitch(center,width=.002,period=72):
  return ridge(center,width)*(np.cos(2*np.pi*period*u)>.20)
 if role=='hem':
  band=(v>.955)*.18; val-=band
  val-=.10*ridge(.955,.0016);height+=.18*ridge(.955,.003);s=stitch(.962,.0017,90);height+=.13*s;val+=.14*s
  # lower seam 2-thread, plain dye, no ornament
  s2=stitch(.982,.0017,90);height+=.10*s2;val+=.10*s2
 elif role in ('cuff','belt'):
  for at in (.09,.90):
   val-=.10*ridge(at,.009);height+=.16*ridge(at,.012);s=stitch(at+(.03 if at<.5 else -.03),.005,48);height+=.14*s;val+=.12*s
  val-=.055*np.cos(2*np.pi*v*4 if role=='belt' else 2*np.pi*v)
 elif role=='bind':
  # existing ribbon UV retained. Subtle woven binding with understated edge thread, not insignia.
  for at in (.10,.90):
   s=stitch(at,.006,60);height+=.10*s;val+=.08*s
 else:
  # seam near garment bottom, front panel stitch only at side/back where cylindrical UV applies.
  val-=.07*ridge(.974,.003);height+=.12*ridge(.974,.006)
  s=stitch(.966,.0017,86);height+=.11*s;val+=.08*s
  if role=='body':
   line=np.exp(-.5*((u-.25)/.0025)**2)+np.exp(-.5*((u-.75)/.0025)**2)
   val-=.06*line;height+=.09*line
 # base relative grayscale avoids changing source declared colors
 col=np.repeat(np.clip(val,.55,1)[:,:,None],3,2)
 dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*.65;dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*.65
 normal=np.stack([-dx,dy,np.ones_like(height)],-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
 mr=np.stack([np.ones_like(rough),np.clip(rough,.65,.95),np.zeros_like(rough)],-1)
 return [('color','image/jpeg',jpeg(col)),('normal','image/png',png(normal*.5+.5)),('rough','image/jpeg',jpeg(mr))]
def cylinder_uv(pos,idx,name):
 y=pos[:,1]; yr=max(float(np.ptp(y)),1e-8)
 # centerline estimated from every near-horizontal ring (sleeves slope); world coordinates remain untouched.
 yc=np.unique(np.round(y,4)); centers=[]
 for yy in yc:
  q=pos[np.abs(y-yy)<.00011]
  if len(q)<3: q=pos[np.abs(y-yy)<.02]
  if not len(q):q=pos
  centers.append((float((q[:,0].min()+q[:,0].max())*.5),float((q[:,2].min()+q[:,2].max())*.5)))
 centers=np.array(centers);cx=np.interp(y,yc,centers[:,0]);cz=np.interp(y,yc,centers[:,1])
 u=np.arctan2(pos[:,0]-cx,pos[:,2]-cz)/(2*np.pi)+.5;v=1-(y-y.min())/yr
 uv=np.column_stack([u,v]).astype('<f4');orders=list(range(len(pos)));out_uv=[a.copy() for a in uv];index_map={};out=[];cap=0;wrap=0; fallback=0
 for tri in idx:
  triuv=uv[tri].copy()
  if np.ptp(triuv[:,0])>.50:triuv[triuv[:,0]<.5,0]+=1;wrap+=1
  z=abs(float(np.linalg.det(np.array([triuv[1]-triuv[0],triuv[2]-triuv[0]]))))
  if z<1e-10:
   # planar caps / degeneracy fallback, use dominant face plane and nonzero scaling
   p=pos[tri];normal=np.cross(p[1]-p[0],p[2]-p[0]);axis=int(np.argmax(abs(normal)));axes=[i for i in range(3) if i!=axis];span=np.maximum(np.ptp(pos[:,axes],axis=0),1e-8)
   triuv=(.15+.70*(p[:,axes]-pos[:,axes].min(axis=0))/span).astype('<f4');cap+=1
   if abs(float(np.linalg.det(np.array([triuv[1]-triuv[0],triuv[2]-triuv[0]]))))<1e-10:
    # not attempting to repair source geometric degeneracy. A tiny UV chart is only a texture coordinate fallback.
    triuv=np.array([[.10,.10],[.12,.10],[.10,.12]],dtype='<f4');fallback+=1
  for old,a in zip(tri,triuv):
   old=int(old)
   if np.array_equal(a,uv[old]):i=old
   else:
    key=(old,*[float(q) for q in a]);i=index_map.get(key)
    if i is None:i=len(orders);index_map[key]=i;orders.append(old);out_uv.append(a.copy())
   out.append(i)
 return np.array(orders),np.array(out,dtype='<u4').reshape(-1,3),np.array(out_uv,dtype='<f4'),{'wrap_tri':wrap,'planar_tri':cap,'fallback':fallback}
def main():
 p=argparse.ArgumentParser();p.add_argument('--input',type=pathlib.Path,required=True);p.add_argument('--output-dir',type=pathlib.Path,required=True);p.add_argument('--sex',choices=sorted(SOURCES),required=True);args=p.parse_args()
 src=args.input.resolve();dest=args.output_dir.resolve();b=src.read_bytes()
 if sha(b)!=SOURCES[args.sex]:raise SystemExit('SOURCE_HASH_MISMATCH')
 if dest.exists():raise SystemExit('PRIVATE_OUTPUT_MUST_BE_NEW')
 j,raw=load(b);pre,preraw=load(b);buf=bytearray(raw);v=j['bufferViews'];access=j['accessors']
 # Existing mesh data and skin bind data left unmodified; new buffer views appended.
 def view(data,target=None):
  buf.extend(bytes((-len(buf))%4));d={'buffer':0,'byteOffset':len(buf),'byteLength':len(data)};buf.extend(data)
  if target:d['target']=target
  v.append(d);return len(v)-1
 def put(a,component,typ,target,orig=None):
  d={'bufferView':view(a.tobytes(),target),'componentType':component,'count':len(a),'type':typ}
  if orig and orig.get('normalized'):d['normalized']=True
  if component==5126 and typ in ('VEC2','VEC3'):
   d['min']=a.min(axis=0).astype(float).tolist();d['max']=a.max(axis=0).astype(float).tolist()
  access.append(d);return len(access)-1
 j['images']=[];j['textures']=[];j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':33071}]
 textures={};report=[]
 for mesh in j['meshes']:
  for q in mesh['primitives']:
   name=mesh['name'];r=role(name);at=q['attributes'];oldat=at.copy();pos=arr(pre,preraw,oldat['POSITION']);idx=arr(pre,preraw,q['indices']).reshape(-1,3)
   if 'TEXCOORD_0' not in at:
    order,outidx,uv,stats=cylinder_uv(pos,idx,name)
    for key,original in oldat.items():
     a=arr(pre,preraw,original);orig=pre['accessors'][original];at[key]=put(a[order],orig['componentType'],orig['type'],34962,orig)
    at['TEXCOORD_0']=put(uv,5126,'VEC2',34962)
    q['indices']=put(outidx.astype('<u2').reshape(-1,1),5123,'SCALAR',34963)
    newidx=outidx
   else:
    order=np.arange(len(pos));newidx=idx;uv=arr(pre,preraw,at['TEXCOORD_0']);stats={'wrap_tri':0,'planar_tri':0,'fallback':0}
   # Exact equality by triangle-corner for every original POSITION,NORMAL,JOINTS,WEIGHTS and existing UV.
   for key,original in oldat.items():
    a=arr(pre,preraw,original)
    got=arr(j,bytes(buf),at[key])
    if not np.array_equal(a[idx],got[newidx]):raise SystemExit('changed indexed original attribute')
   uvtris=uv[newidx];d1=uvtris[:,1]-uvtris[:,0];d2=uvtris[:,2]-uvtris[:,0];uvarea=np.abs(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])
   if np.min(uvarea)<1e-10 or stats['fallback']>0:raise SystemExit('degenerate source UV chart '+name+' '+str(stats)+' min '+str(uvarea.min()))
   if r not in textures:
    tt={}
    for typ,mime,data in cloth_map(r):
     j['images'].append({'name':'procedural_'+r+'_'+typ,'mimeType':mime,'bufferView':view(data)})
     j['textures'].append({'source':len(j['images'])-1,'sampler':0});tt[typ]=len(j['textures'])-1
    textures[r]=tt
   tt=textures[r];mat=j['materials'][q['material']]
   mat['pbrMetallicRoughness']['baseColorTexture']={'index':tt['color']}
   mat['pbrMetallicRoughness']['metallicRoughnessTexture']={'index':tt['rough']}
   mat['pbrMetallicRoughness']['roughnessFactor']=1
   mat['normalTexture']={'index':tt['normal'],'scale':.70}
   report.append({'mesh':name,'role':r,'old_vertices':len(pos),'new_vertices':len(order),'triangles':len(idx),'UV_degenerate':int(np.count_nonzero(uvarea<1e-10)),**stats})
 if j.get('nodes')!=pre.get('nodes') or j.get('skins')!=pre.get('skins') or j.get('animations')!=pre.get('animations') or bytes(buf[:len(raw)])!=raw:raise SystemExit('source originals changed')
 buf.extend(bytes((-len(buf))%4));j['buffers'][0]['byteLength']=len(buf)
 js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4)
 res=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf
 dest.mkdir(parents=True);out=dest/'candidate.glb';out.write_bytes(res)
 receipt={'source_sha256':sha(b),'parent_original_sha256':PARENT[args.sex],'candidate_sha256':sha(res),'recipe_sha256':sha(pathlib.Path(__file__).read_bytes()),'source_binary_prefix_preserved':True,'source_material_colors_preserved':True,'original_triangle_corners_and_skin_weights_exact':True,'source_rig_and_skin_nodes_preserved':True,'meshes':report,'textures':len(j['images']),'scope':'Private garment-only surface detail; authored procedural neutral weave/roughness and plain seam thread/hem facing, no invented rank motif, no geometry displacement, body fit/walk/publication NOT approved.'}
 (dest/'evidence.json').write_text(json.dumps(receipt,indent=2)+'\n');print(json.dumps(receipt))
if __name__=='__main__':main()

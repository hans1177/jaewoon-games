"""Enhance only verified embedded normal and roughness maps. Preserve base color, mesh, UVs and all skinning bytes."""
import hashlib, io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image
source=Path(sys.argv[1]);output=Path(sys.argv[2]);output.mkdir(parents=True,exist_ok=True)
def chunk(src,o):
 n,t=struct.unpack_from('<II',src,o);return src[o+8:o+8+n],t
def pack(data,t):
 data+= (b' ' if t==0x4E4F534A else b'\0')*((-len(data))%4)
 return struct.pack('<II',len(data),t)+data
summary=[]
for f in sorted(source.glob('outfit_*.glb')):
 a=f.read_bytes();j,_=chunk(a,12);bin,t=chunk(a,20+len(j));d=json.loads(j);assert t==0x004e4942
 views=d['bufferViews']; count=len(views); imgs={}; tex=d['textures']; names=d['images']
 family=f.stem.split('_')[1]; period=12 if family in ('china','italy','med','ottoman') else 7 if family in ('korea','swahili','desert') else 9
 for m in d['materials']:
  if (k:=m.get('normalTexture')) is not None:imgs[tex[k['index']]['source']]='normal'
  if (k:=m.get('pbrMetallicRoughness',{}).get('metallicRoughnessTexture')) is not None:
   ix=tex[k['index']]['source']
   if ix in imgs: raise ValueError('combined conflicting images')
   imgs[ix]='rough'
 if not imgs:continue
 extra=bytearray()
 changed=[]
 for ix,k in imgs.items():
  rec=names[ix];v=views[rec['bufferView']];a0=v.get('byteOffset',0)
  raw=bin[a0:a0+v['byteLength']]
  im=np.asarray(Image.open(io.BytesIO(raw)).convert('RGB')).copy()
  y,x=np.indices(im.shape[:2]);phase=(x//period+y//period)%2
  warp=np.sin(2*np.pi*x/period); weft=np.sin(2*np.pi*y/period)
  if k=='normal':
   n=im.astype(np.float32)/127.5-1;n[:,:,0]+=warp*(.023+.024*phase);n[:,:,1]+=weft*(.047-.024*phase)
   n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),.01)
   im=np.clip((n+1)*127.5,0,255).astype(np.uint8)
  else:im[:,:,1]=np.clip(im[:,:,1].astype(float)+2.4*warp+2.4*weft,0,255)
  fp=io.BytesIO();Image.fromarray(im).save(fp,'PNG',optimize=True);enc=fp.getvalue()
  extra+=b'\0'*((-(len(bin)+len(extra)))%4);o=len(bin)+len(extra);extra+=enc
  rec['bufferView']=len(views);rec['mimeType']='image/png';views.append({'buffer':0,'byteOffset':o,'byteLength':len(enc)})
  changed.append({'channel':k,'sha256':hashlib.sha256(enc).hexdigest()})
 d['buffers'][0]['byteLength']=len(bin)+len(extra)
 buf=pack(json.dumps(d,separators=(',',':')).encode(),0x4E4F534A)+pack(bin+extra,0x004e4942)
 (output/f.name).write_bytes(struct.pack('<4sII',b'glTF',2,12+len(buf))+buf)
 summary.append({'name':f.name,'source_sha256':hashlib.sha256(a).hexdigest(),'mesh_and_existing_buffer_bytes_preserved':len(bin),'changed':changed})
(output/'material-report.json').write_text(json.dumps(summary,indent=2)+'\n')
print(len(summary), 'resident source models')

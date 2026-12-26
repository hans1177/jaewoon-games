import argparse,struct,json,pathlib,io,hashlib
from PIL import Image
p=argparse.ArgumentParser();p.add_argument('--input',required=True);p.add_argument('--output',required=True);p.add_argument('--size',type=int,default=512);a=p.parse_args()
src=pathlib.Path(a.input);dst=pathlib.Path(a.output)
if not src.is_file() or dst.exists() or src.resolve()==dst.resolve() or a.size<1 or a.size>4096: raise SystemExit('Invalid input/output or size; no overwrite')
b=src.read_bytes();magic,ver,total=struct.unpack_from('<4sII',b)
if (magic,ver,total)!=(b'glTF',2,len(b)): raise SystemExit('Invalid GLB header')
off=12;chunks=[]
while off<len(b):
 n,t=struct.unpack_from('<I4s',b,off);off+=8;chunks.append((t,b[off:off+n]));off+=n
if [x[0] for x in chunks]!=[b'JSON',b'BIN\0']: raise SystemExit('Expected embedded GLB JSON/BIN chunks')
j=json.loads(chunks[0][1]); old=chunks[1][1];views=j['bufferViews']; imgs={i['bufferView']:i for i in j['images']}; normal_imgs={j['textures'][m['normalTexture']['index']]['source'] for m in j['materials'] if 'normalTexture' in m}; normal_views={j['images'][i]['bufferView'] for i in normal_imgs}
new=bytearray();geom_hash=hashlib.sha256()
for idx,v in enumerate(views):
 data=old[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
 if idx in imgs:
  im=Image.open(io.BytesIO(data)).convert('RGB');im.thumbnail((a.size,a.size),Image.Resampling.LANCZOS)
  buf=io.BytesIO()
  if idx in normal_views:im.save(buf,format='PNG',optimize=True);imgs[idx]['mimeType']='image/png'
  else:im.save(buf,format='JPEG',quality=91,subsampling=0,optimize=True);imgs[idx]['mimeType']='image/jpeg'
  data=buf.getvalue()
 else:geom_hash.update(data)
 new.extend(bytes((-len(new))%4));v['byteOffset']=len(new);v['byteLength']=len(data);new+=data
new.extend(bytes((-len(new))%4));j['buffers'][0]['byteLength']=len(new)
js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4)
res=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(new))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(new),b'BIN\0')+new
with dst.open('xb') as out: out.write(res)
print(src.name,'source',len(b),'optimized',len(res),'geometry digest',geom_hash.hexdigest(),'source sha',hashlib.sha256(b).hexdigest(),'optimized sha',hashlib.sha256(res).hexdigest())

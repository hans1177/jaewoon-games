import urllib.request,json,hashlib,pathlib,concurrent.futures
from PIL import Image
p=pathlib.Path(__file__).resolve().parent
UA='SeaLedgerAssetReview/1.0 (https://github.com/hans1177/jaewoon-games; manual material evaluation)'
jobs=[]
for id in ['fine_grained_wood','rough_wood']:
 d=json.loads((p/(id+'.json')).read_text())
 for kind,fmt in [('Diffuse','jpg'),('nor_gl','png'),('Rough','png')]:
  info=d[kind]['1k'][fmt];jobs.append((id,kind,fmt,info))
def fetch(q):
 id,kind,fmt,info=q;fn=f'{id}_{kind.lower()}_1k.{fmt}';dest=p/fn
 if not dest.exists():
  req=urllib.request.Request(info['url'],headers={'User-Agent':UA})
  with urllib.request.urlopen(req,timeout=50) as f: b=f.read()
  assert hashlib.md5(b).hexdigest()==info['md5'] and len(b)==info['size']
  dest.write_bytes(b)
 b=dest.read_bytes();assert hashlib.md5(b).hexdigest()==info['md5'] and len(b)==info['size']
 im=Image.open(dest);print(fn,im.size,im.mode,len(b),flush=True)
 return {'asset':id,'kind':kind,'file':fn,'url':info['url'],'official_md5':info['md5'],'local_md5':hashlib.md5(b).hexdigest(),'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b),'dimensions':list(im.size),'mode':im.mode}
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool: rows=list(pool.map(fetch,jobs))
receipt={'source':'Official Poly Haven public assets, CC0 https://polyhaven.com/license','api':'https://github.com/Poly-Haven/Public-API','author':'Rob Tuytel','files':rows}
(p/'source_receipt.json').write_text(json.dumps(receipt,indent=2))

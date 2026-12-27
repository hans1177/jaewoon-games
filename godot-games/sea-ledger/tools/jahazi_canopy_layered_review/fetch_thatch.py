import json,pathlib,hashlib,urllib.request,concurrent.futures
from PIL import Image
p=pathlib.Path(__file__).resolve().parent
d=json.loads((p/'thatch_roof_angled.json').read_text())
def fetch(k):
 fmt='jpg' if k=='Diffuse' else 'png';q=d[k]['1k'][fmt];f=p/(k.lower()+'.'+fmt)
 if not f.exists():
  req=urllib.request.Request(q['url'],headers={'User-Agent':'SeaLedgerAssetReview/1.0 (https://github.com/hans1177/jaewoon-games; manual material evaluation)'})
  with urllib.request.urlopen(req,timeout=55) as r:b=r.read()
  assert hashlib.md5(b).hexdigest()==q['md5'] and len(b)==q['size'];f.write_bytes(b)
 b=f.read_bytes();assert hashlib.md5(b).hexdigest()==q['md5'] and len(b)==q['size'];im=Image.open(f)
 return {'file':f.name,'kind':k,'url':q['url'],'official_md5':q['md5'],'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b),'size':list(im.size),'mode':im.mode}
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:rows=list(pool.map(fetch,['Diffuse','nor_gl','Rough']))
(p/'source_receipt.json').write_text(json.dumps({'asset':'https://polyhaven.com/a/thatch_roof_angled','license':'CC0 https://polyhaven.com/license','proxy':'Reed thatch photo as artistic micro-fiber texture proxy; not genuine palm leaf/makuti species or exact 1517 proof.','files':rows},indent=2));print(rows)

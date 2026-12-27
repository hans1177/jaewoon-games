"""Optional explicit review-only reconstruction. Network downloads are limited to pinned public CC0 inputs."""
import urllib.request,hashlib,tempfile,subprocess,shutil,struct,json,os
from pathlib import Path
HERE=Path(__file__).resolve().parent
SOURCE='https://raw.githubusercontent.com/hans1177/jaewoon-games/1a2e99c77f65ab2a6d3c5db8d34b68b0b989f0e2/godot-games/sea-ledger/tools/ship_material_candidate/nau_split_v3_private.glb'
PREFIX='https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/'
URLS={'wood_Diffuse.jpg':'wood_planks_grey/wood_planks_grey_diff_1k.jpg','wood_Displacement.jpg':'wood_planks_grey/wood_planks_grey_disp_1k.jpg','wood_Rough.jpg':'wood_planks_grey/wood_planks_grey_rough_1k.jpg','linen_AO.jpg':'rough_linen/rough_linen_ao_1k.jpg','linen_Rough.jpg':'rough_linen/rough_linen_rough_1k.jpg'}
def fetch(url,expected):
 with urllib.request.urlopen(url,timeout=45) as r:b=r.read()
 assert hashlib.sha256(b).hexdigest()==expected,url
 return b
receipt=json.load(open(HERE/'geometry_receipt.json'))
with tempfile.TemporaryDirectory(prefix='nau-private-review-') as tmp:
 t=Path(tmp);src=fetch(SOURCE,receipt['source_sha256']);(t/'nau.glb').write_bytes(src)
 n=struct.unpack_from('<I',src,12)[0];j=json.loads(src[20:20+n]);raw=src[28+n:]
 for i in [0,1]:
  v=j['bufferViews'][j['images'][i]['bufferView']];b=raw[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']];name=f'embedded{i}.jpg'
  assert hashlib.sha256(b).hexdigest()==receipt['maps'][name];(t/name).write_bytes(b)
 for name,url in URLS.items():(t/name).write_bytes(fetch(PREFIX+url,receipt['maps'][name]))
 for name in ['portable_extract.json','build_portable.py']:shutil.copy(HERE/name,t/name)
 subprocess.run(['python','-P','build_portable.py'],cwd=t,check=True)
 for name in ['nau_v7m_review.glb',*receipt['maps'].keys(),'sail_profiles.json']:
  new=t/'portable_nau_review'/name
  if name=='nau_v7m_review.glb':assert hashlib.sha256(new.read_bytes()).hexdigest()==receipt['portable_glb_sha256']
  target=HERE/name
  if target.exists():assert target.read_bytes()==new.read_bytes(),f'Existing review file differs: {target.name}'
  else:shutil.copy(new,target)
 print('Verified portable review assets ready locally; no game files or publishing.')

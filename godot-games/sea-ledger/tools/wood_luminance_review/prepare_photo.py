from pathlib import Path
import hashlib,urllib.request
p=Path(__file__).resolve().parent/'fixture'/'wood_Diffuse.jpg'; expected='d758be23e8fe7bfbd73bc4ab257cfd59406e1835f6557c12a67cd4fdb15de0d8'
if p.exists():assert hashlib.sha256(p.read_bytes()).hexdigest()==expected
else:
 with urllib.request.urlopen('https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/wood_planks_grey/wood_planks_grey_diff_1k.jpg',timeout=45) as r:b=r.read()
 assert hashlib.sha256(b).hexdigest()==expected;p.write_bytes(b)

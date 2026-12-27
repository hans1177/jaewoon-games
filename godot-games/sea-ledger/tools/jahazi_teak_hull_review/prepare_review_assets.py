"""Opt-in private review asset retrieval, exact SHA pins, refuses different existing files."""
import pathlib,urllib.request,hashlib
HERE=pathlib.Path(__file__).resolve().parent/'fixture'
URL='https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/wood_planks_grey/'
SOURCES={'jahazi.glb':('https://raw.githubusercontent.com/hans1177/jaewoon-games/6512cb4915e3a7ec0520566153f26030373986c1/godot-games/sea-ledger/assets/ships/jahazi.glb','174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934'),'wood_Diffuse.jpg':(URL+'wood_planks_grey_diff_1k.jpg','d758be23e8fe7bfbd73bc4ab257cfd59406e1835f6557c12a67cd4fdb15de0d8'),'wood_Displacement.jpg':(URL+'wood_planks_grey_disp_1k.jpg','921dc7d6e111df5a25e6d91601858eca0d0996c6af70e69f02bd62a7241bae3a'),'wood_Rough.jpg':(URL+'wood_planks_grey_rough_1k.jpg','ef640502cec94bd2b6500e252891a778a7a721be16b5536d4efc9fe4d99b12aa')}
for name,(url,exp) in SOURCES.items():
 p=HERE/name
 if p.exists():assert hashlib.sha256(p.read_bytes()).hexdigest()==exp;continue
 with urllib.request.urlopen(url,timeout=45) as r:b=r.read()
 assert hashlib.sha256(b).hexdigest()==exp; p.write_bytes(b)

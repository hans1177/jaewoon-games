"""Explicit opt-in private review source/map reconstruction; refuses mismatched existing files."""
import pathlib,urllib.request,hashlib
HERE=pathlib.Path(__file__).resolve().parent/'fixture'
SOURCES={
'jahazi.glb':('https://raw.githubusercontent.com/hans1177/jaewoon-games/6512cb4915e3a7ec0520566153f26030373986c1/godot-games/sea-ledger/assets/ships/jahazi.glb','174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934'),
'linen_AO.jpg':('https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rough_linen/rough_linen_ao_1k.jpg','05076a86deb0d7e60e722f746339a2598c3449e4fc013ac4ad63edebf1f16420'),
'linen_Rough.jpg':('https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rough_linen/rough_linen_rough_1k.jpg','734ad6718841a6e296aacaa6e9ee2e1686eed5f62bb8d71c915c5605e162bcb4'),
'linen_diff.jpg':('https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rough_linen/rough_linen_diff_1k.jpg','04897d7611d7390ddf5b2c6f7273f448dfc48341fdbd1f4f207fa30b331d7f57'),
'linen_nor_gl.jpg':('https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rough_linen/rough_linen_nor_gl_1k.jpg','e2402166d1a489f7414814e69e1836ab672aa24e30bec2d41fea356f81687e53')}
for name,(url,expected) in SOURCES.items():
 p=HERE/name
 if p.exists():
  assert hashlib.sha256(p.read_bytes()).hexdigest()==expected,f'Mismatched existing {p}'
  continue
 with urllib.request.urlopen(url,timeout=45) as r:b=r.read()
 assert hashlib.sha256(b).hexdigest()==expected,name
 p.write_bytes(b)

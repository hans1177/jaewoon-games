"""Derive three CC0 wood albedo variants from exact previously verified #22424 pack."""
from zipfile import ZipFile
from PIL import Image
from io import BytesIO
import hashlib,numpy as np
z=ZipFile('../ship_wood_optional_material_pack.zip')
raw=z.read('pack/fine_grained_wood_near_albedo.webp')
assert hashlib.sha256(raw).hexdigest()=='8797fd9568d4177a281e4218faec092126f2e9526b50a678aff61c1c14bc4a3f'
a=np.asarray(Image.open(BytesIO(raw)).convert('RGB'),dtype=float)/255.;g=a.mean(2)
g=((g-np.quantile(g,.05))/max(np.quantile(g,.95)-np.quantile(g,.05),.01)).clip(0,1)
for name,base,amp in [('carved_aged',(.36,.24,.13),.17),('worn_gold',(.56,.39,.18),.17),('mount_dark',(.22,.14,.075),.12)]:
 col=(np.array(base)[None,None,:]+amp*(g[...,None]-.5)).clip(0,1)
 Image.fromarray((col*255).astype('uint8'),'RGB').resize((512,512)).save(name+'.png')

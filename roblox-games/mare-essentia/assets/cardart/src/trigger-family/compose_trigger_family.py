"""Compose the five original Mare detail trigger glyphs in their stable atlas order."""
from io import BytesIO
from pathlib import Path
import argparse, subprocess
import numpy as np
from PIL import Image
p=Path(__file__).parent
parser=argparse.ArgumentParser()
parser.add_argument('out',type=Path)
args=parser.parse_args()
jobs=(('hold','turn'),('tactic','leader','react'))
cells={}
for batch in jobs:
    rng=np.random.default_rng(426)
    for k in batch:
        b=subprocess.check_output(['inkscape',str(p/(k+'.svg')),'--export-type=png','--export-width=384','--export-filename=-'],stderr=subprocess.DEVNULL)
        z=np.array(Image.open(BytesIO(b)).convert('RGBA'))
        grain=rng.normal(0,3.5,z.shape[:2])
        z[:,:,:3]=np.clip(z[:,:,:3].astype(float)+grain[:,:,None],0,255).astype('uint8')
        a=Image.fromarray(z)
        if k in ('hold','turn'):
            a=a.resize((128,128),Image.Resampling.LANCZOS)
        else:
            a=a.crop(a.getchannel('A').point(lambda v:255 if v>48 else 0).getbbox())
            a.thumbnail((96,91),Image.Resampling.LANCZOS)
            z=Image.new('RGBA',(128,128))
            z.alpha_composite(a,((128-a.width)//2,(128-a.height)//2));a=z
        cells[k]=a
atlas=Image.new('RGBA',(640,128))
for pos,k in enumerate(('hold','turn','react','tactic','leader')):
    atlas.paste(cells[k],(pos*128,0))
atlas.save(args.out,optimize=True)

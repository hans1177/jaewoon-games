"""Compose the original Mare circular pass bezel; the game supplies button text."""
from io import BytesIO
from pathlib import Path
import argparse, subprocess
import numpy as np
from PIL import Image
p=argparse.ArgumentParser()
p.add_argument("output",type=Path)
a=p.parse_args()
svg=Path(__file__).with_name("ui_mare_pass_round.svg")
r=subprocess.check_output(['inkscape',str(svg),'--export-type=png','--export-width=432','--export-filename=-'],stderr=subprocess.DEVNULL)
pixels=np.array(Image.open(BytesIO(r)).convert("RGBA"))
g=np.random.default_rng(74).normal(0,2.3,pixels.shape[:2])
pixels[:,:,:3]=np.clip(pixels[:,:,:3].astype(float)+g[:,:,None],0,255).astype("uint8")
Image.fromarray(pixels).save(a.output,optimize=True)

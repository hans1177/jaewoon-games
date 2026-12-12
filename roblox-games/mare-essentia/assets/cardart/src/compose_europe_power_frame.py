#!/usr/bin/env python3
"""Composite the Mare EU card power frame from its registered border and editable inlay."""
import argparse
import io
import random
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageFilter

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--base", type=Path, default=here.parent / "ui_frame_europe.png")
parser.add_argument("--vector", type=Path, default=here / "europe-inlaid.svg")
parser.add_argument("--output", type=Path)
args = parser.parse_args()
src = Image.open(args.base).convert("RGBA").resize((700, 1000), Image.Resampling.LANCZOS)
raster = subprocess.check_output(
    ["inkscape", str(args.vector), "--export-width=741", "--export-type=png", "--export-filename=-"],
    stderr=subprocess.DEVNULL,
)
ins = Image.open(io.BytesIO(raster)).convert("RGBA").resize((208, 187), Image.Resampling.LANCZOS)
ref=src.crop((0,0,124,122))
# Extend real weathering from the upper and left borders along the newly sculpted corner.
l=ref.convert('L'); la=ref.getchannel('A'); blur=l.filter(ImageFilter.GaussianBlur(1.2)); rng=random.Random(548)
for y in range(ins.height):
 for x in range(ins.width):
  r,g,b,a=ins.getpixel((x,y))
  if not a:continue
  if x < 32 or y < 24:
   xx=min(123,(x*3+y)%111) if y<24 else (x*3+y)%13
   yy=(y*3+x)%11 if y<24 else min(119,(x+y*3)%111)
  else:
   xx=(x*3+y//7)%120; yy=(y*2+x//8)%20
  raw=l.getpixel((xx,yy)); al=la.getpixel((xx,yy))
  grain=((raw-blur.getpixel((xx,yy)))*.36 if al>145 else 0)+rng.uniform(-3.5,3.5)*min(1,y/16)
  if min(x,y)<16:
   q=src.getpixel((x+1,y+1)); mix=(1-min(x,y)/16)*.82*(q[3]/255)
   if mix:r,g,b=tuple(round(k*(1-mix)+j*mix) for k,j in zip((r,g,b),q[:3]))
  ins.putpixel((x,y),tuple(max(0,min(255,round(v+grain))) for v in (r,g,b))+(a,))
src.alpha_composite(ins,(1,1))
src.save(args.output or sys.stdout.buffer, format="PNG", optimize=True)

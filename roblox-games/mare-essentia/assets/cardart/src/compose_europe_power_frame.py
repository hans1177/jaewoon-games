#!/usr/bin/env python3
"""Render the engraved lip from SVG masks and composite it onto the approved EU frame."""
import argparse
import sys
from pathlib import Path
from io import BytesIO
import re, subprocess
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter
p=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("--base",type=Path,default=p.parent/"ui_frame_europe.png")
parser.add_argument("--vector",type=Path,default=p/"europe-inlaid.svg")
parser.add_argument("--output",type=Path)
args=parser.parse_args()
src=args.base
frame=Image.open(src).convert('RGBA').resize((700,1000),Image.Resampling.LANCZOS)
S=3; w=207*S; h=180*S
raw=args.vector.read_text(encoding="utf-8")
def mask(part):
 v=re.sub(r'<path id="'+('enamel' if part=='metal' else 'metal')+r'"[^>]+/>','',raw)
 b=subprocess.check_output(['inkscape','--pipe','--export-type=png','--export-width='+str(w),'--export-filename=-'],input=v.encode('utf-8'),stderr=subprocess.DEVNULL)
 return np.asarray(Image.open(BytesIO(b)).convert('RGBA'))[...,3]/255.0
am=mask('metal'); ai=mask('enamel')
outer=am>.53; inner=ai>.53
dist=distance_transform_edt(outer)/S
din=(distance_transform_edt(inner)-distance_transform_edt(~inner))/S
# Bake one physically shaded bevel into the corner’s metal lip; numbers stay live text.
height=(1-np.exp(-dist/2.4))*3.9 - (1/(1+np.exp(-np.clip(din/1.6,-50,50))))*3.3
height+=.6*np.exp(-((din+3)/2.1)**2)
height=gaussian_filter(height,1)
gy,gx=np.gradient(height)
n=np.stack([-gx*S,-gy*S,np.ones_like(gx)],2); n/=np.linalg.norm(n,axis=2,keepdims=True)
def unit(v):
 a=np.array(v);return a/np.linalg.norm(a)
light=unit([-.65,-.52,1.15]);half=unit(light+np.array([0,0,1]))
lit=np.clip(n@light,0,1)
spec=np.power(np.clip(n@half,0,1),30)
rng=np.random.default_rng(829)
noise=rng.normal(size=(h,w))
grain=gaussian_filter(noise,(4,.8))*.8+gaussian_filter(noise,6)*3+noise*.22
yy,xx=np.mgrid[0:h,0:w]
grain+=np.sin(xx/32+yy/120)*.05+np.sin(xx/157+yy/62)*.08
copper=np.array([99,50,36]); c=np.array([52,30,28])
coat=np.clip((din+1)/4,0,1)
base=(copper[None,None,:]*(1-coat[:,:,None])+c[None,None,:]*coat[:,:,None])
rgb=base*(.72+lit[:,:,None]*.49+grain[:,:,None]*.16)
rgb+=spec[:,:,None]*np.array([133,79,47])*(1-coat[:,:,None])*.78
# A narrow pale edge reflects light at the shoulder, instead of an extra ornament.
shoulder=np.exp(-((din+4.3)/.78)**2)*(1-coat)*np.clip((1-yy/h)*.76+.15,0,1)
rgb+=shoulder[...,None]*np.array([38,22,12])
rgb=np.uint8(np.clip(rgb,0,255))
im=Image.fromarray(np.dstack((rgb,np.uint8(am*255))),'RGBA').resize((207,180),Image.Resampling.LANCZOS)
# Keep the transition flush with the original top and left patina.
for y in range(180):
 for x in range(207):
  a=im.getpixel((x,y)); b=frame.getpixel((x,y));m=(1-min(9,min(x,y))/9)*b[3]/255*.86
  if a[3] and m:im.putpixel((x,y),tuple(round(i*(1-m)+j*m) for i,j in zip(a[:3],b[:3]))+(a[3],))
frame.alpha_composite(im)
frame.save(args.output or sys.stdout.buffer,format='PNG',optimize=True)

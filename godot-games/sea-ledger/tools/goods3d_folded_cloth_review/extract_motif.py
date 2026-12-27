#!/usr/bin/env python3
"""Exact project-original motif extraction for authored folded textile mesh."""
from PIL import Image
import numpy as np, hashlib,json
from pathlib import Path
p=Path("original_art.png");assert hashlib.sha256(p.read_bytes()).hexdigest()=="ea9ee94411127db9d4a9dfde2d9759dbab17162e331abc55898bac16c3365b27"
im=Image.open(p).convert('RGBA')
src=np.array([[216,80],[452,166],[319,346],[52,260]],float);dst=np.array([[0,0],[511,0],[511,383],[0,383]],float)
A=[];B=[]
for (x,y),(u,v) in zip(dst,src):
 A.extend([[x,y,1,0,0,0,-u*x,-u*y],[0,0,0,x,y,1,-v*x,-v*y]]);B.extend([u,v])
coef=np.linalg.solve(np.array(A),np.array(B))
patch=im.transform((512,384),Image.Transform.PERSPECTIVE,coef,Image.Resampling.BICUBIC)
assert np.asarray(patch.getchannel('A')).min()>=250
patch.save("rectified_art.png")
# One complete visible flower repeat with adjacent source diamond: y86..201.
# Source art has a mild skew in the stripe, so row-wise horizontal rectification aligns the red band.
a=np.asarray(patch.convert('RGB'),dtype='float32')[86:202].copy()
red=(a[:,:,0]>1.30*a[:,:,2])&(a[:,:,0]>1.22*a[:,:,1])&(a[:,:,0]>55)
cent=np.array([np.median(np.where(r)[0]) for r in red])
assert np.isfinite(cent).all()
target=np.median(cent)
correct=np.empty_like(a)
for y in range(len(a)):
 dx=float(cent[y]-target);assert abs(dx)<20
 for ch in range(3):correct[y,:,ch]=np.interp(np.arange(512)+dx,np.arange(512),a[y,:,ch])
# Use two short blue/red boundary strips for periodic transition; no new motif painted.
# Preserve all central flower/diamond pixels; blend only 4 rows on each tile edge.
for i in range(4):
 w=(4-i)/8
 top=correct[i].copy();bot=correct[-1-i].copy()
 correct[i]=top*(1-w)+bot*w;correct[-1-i]=bot*(1-w)+top*w
tile=Image.fromarray(np.round(np.clip(correct,0,255)).astype('uint8'),'RGB').resize((512,128),Image.Resampling.LANCZOS)
tile.save('motif_tile.png')
# Real existing CC0 cloth normal, downsample/tile for repeated cloth artwork, not synthesized photo.
n=Path("one_cloth_n.webp");assert hashlib.sha256(n.read_bytes()).hexdigest()=="3ceae5b790657024d58ccf5c651675e98b04c2345f6378cde0e6b4180f0e4ec5"
normal=Image.open(n).convert('RGB').resize((128,128),Image.Resampling.LANCZOS)
normal_tile=Image.new('RGB',(512,128))
for i in range(4):normal_tile.paste(normal,(i*128,0))
normal_tile.save("weave_normal.png")
print(json.dumps({"source_sha256":hashlib.sha256(p.read_bytes()).hexdigest(),"source_quad":src.tolist(),"rectified_size":[512,384],"source_repeat_rows":[86,202],"output_size":[512,128],"red_center_delta_max":float(np.max(abs(cent-target))),"alpha_min":int(np.asarray(patch.getchannel('A')).min()),"motif_tile_sha256":hashlib.sha256(Path('motif_tile.png').read_bytes()).hexdigest(),"note":"Tile is one visible actual repeated motif, reverse and side repetition artistic inference; no unseen original artwork reconstruction. Existing baked light preserved in source colors."},indent=2))

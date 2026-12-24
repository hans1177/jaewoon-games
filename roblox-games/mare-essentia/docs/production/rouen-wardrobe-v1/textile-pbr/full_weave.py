from pathlib import Path
import numpy as np
from PIL import Image
import json
N=256
y,x=np.indices((N,N))
rng=np.random.default_rng(18490)
def write(p,x):
 Image.fromarray(np.clip(x,0,255).astype(np.uint8)).save(p,optimize=True)
swatches=[]
for key,base,period,matt,k in [
 ('joseon-hemp',(159,128,91),8,.86,.34),
 ('edo-indigo',(41,62,91),8,.76,.26),
 ('ming-silk',(119,53,42),16,.51,.17),
 ('naval-wool',(42,56,74),8,.89,.27),
 ('linen-doublet',(141,124,91),8,.83,.27),
 ('venetian-brocade',(105,48,62),16,.61,.2),
 ('winter-felt',(73,79,70),8,.92,.34),
 ('deck-leather',(84,49,29),16,.72,.3),
 ('hat-felt',(79,59,39),8,.88,.27),
 ('soft-brass',(151,112,40),16,.39,.12)]:
 d=Path(key);d.mkdir(exist_ok=True)
 a=2*np.pi*x/period;b=2*np.pi*y/period
 cross=np.where((x//(period//2)+y//(period//2))%2==0,1,-1)
 warp=(.5+.5*np.cos(a))**2; weft=(.5+.5*np.cos(b))**2
 n=rng.normal(0,.12,(N,N))
 height=(warp*(.7+.3*cross)+weft*(.7-.3*cross))*.42+n*.14
 if key in ('ming-silk','venetian-brocade'):height+=.10*np.cos(a+b)+.08*np.cos((x-y)*2*np.pi/64)
 if key=='deck-leather':height=.9*np.sin(a+.15*np.sin(b))*np.cos(b*.63)+.13*n
 if key in ('hat-felt','winter-felt'):height=warp*.14+weft*.12+.36*n+.10*np.cos((x+y)*2*np.pi/32)
 if key=='soft-brass':height=.04*(a%2)+.1*n
 if key=='joseon-hemp':height+=.075*np.sin(x*2*np.pi/64+b*.17)
 dye=(.85+.24*height+.028*np.cos(x*2*np.pi/128)*np.sin(y*2*np.pi/128))
 col=np.array(base)[None,None,:]*dye[:,:,None]
 write(d/'basecolor.png',col)
 dx=(np.roll(height,-1,1)-np.roll(height,1,1))*k
 dy=(np.roll(height,-1,0)-np.roll(height,1,0))*k
 normals=np.stack((-dx,-dy,np.ones_like(dx)),axis=-1)
 normals/=np.linalg.norm(normals,axis=-1,keepdims=True)
 write(d/'normal_gl.png',(normals*.5+.5)*255)
 rough=np.clip(matt-.16*height+n*.025,0,1)
 write(d/'roughness.png',rough*255)
 metal=np.ones((N,N))*.78 if key=='soft-brass' else np.zeros((N,N))
 write(d/'metalness.png',metal*255)
 write(d/'gltf_orm.png',np.stack((np.ones_like(rough),rough,metal),axis=-1)*255)
 shade=np.clip(.87+normals[:,:,0]*.55+normals[:,:,1]*.4,.65,1.15)
 swatches.append((key,np.clip(col*shade[:,:,None],0,255).astype(np.uint8)))

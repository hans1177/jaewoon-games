from pathlib import Path
import numpy as np
from PIL import Image
import json
N=512
y,x=np.indices((N,N))
rng=np.random.default_rng(18490)
def write(p,x):
 Image.fromarray(np.clip(x,0,255).astype(np.uint8)).save(p,optimize=True)
swatches=[]
for key,base,period,matt,k in [
 ('joseon-hemp',(159,128,91),8,.86,.34),
 ('edo-indigo',(41,62,91),8,.76,.26),
 ('ming-silk',(119,53,42),16,.51,.17)]:
 d=Path(key);d.mkdir(exist_ok=True)
 a=2*np.pi*x/period;b=2*np.pi*y/period
 cross=np.where((x//(period//2)+y//(period//2))%2==0,1,-1)
 warp=(.5+.5*np.cos(a))**2; weft=(.5+.5*np.cos(b))**2
 n=rng.normal(0,.12,(N,N))
 height=(warp*(.7+.3*cross)+weft*(.7-.3*cross))*.42+n*.14
 if key=='ming-silk':height+=.10*np.cos(a+b)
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
 write(d/'metalness.png',np.zeros((N,N)))
 write(d/'gltf_orm.png',np.stack((np.ones_like(rough),rough,np.zeros_like(rough)),axis=-1)*255)
 shade=np.clip(.87+normals[:,:,0]*.55+normals[:,:,1]*.4,.65,1.15)
 swatches.append((key,np.clip(col*shade[:,:,None],0,255).astype(np.uint8)))
from PIL import ImageDraw
im=Image.new('RGB',(1216,516),(37,34,32)); dr=ImageDraw.Draw(im)
for idx,(key,sw) in enumerate(swatches):
 x0=16+idx*400
 im.paste(Image.fromarray(sw).resize((384,432)),(x0,16))
 dr.text((x0,467),key,fill=(241,225,191))
im.save('mare-weave-preview.png')

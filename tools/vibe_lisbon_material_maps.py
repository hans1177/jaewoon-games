import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image
from pathlib import Path
import argparse
parser=argparse.ArgumentParser();parser.add_argument('--out',required=True,type=Path);args=parser.parse_args();D=args.out.resolve();
if D.exists():raise SystemExit('Output folder exists; no overwrite')
D.mkdir(parents=True)
N=1024; rng=np.random.default_rng(1517)
def noise(s,anis=None):
 x=gaussian_filter(rng.standard_normal((N,N)),s if anis is None else anis,mode='wrap');return np.clip(x/(x.std()+1e-9),-3,3)
def save(n,col,rough,h):
 col=np.clip(col,0,1);Image.fromarray(np.uint8(col*255+.5)).save(D/(n+'_color.png'),optimize=True)
 Image.fromarray(np.uint8(np.clip(rough,0,1)*255+.5)).save(D/(n+'_rough.png'),optimize=True)
 dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))/2;dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))/2
 norm=np.stack([-dx*2.7,dy*2.7,np.ones_like(h)],-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True);Image.fromarray(np.uint8((norm*.5+.5)*255+.5)).save(D/(n+'_normal.png'),optimize=True)
fine=noise(.8);medium=noise(4);large=noise(33);very=noise(90)
for n,base in [('lime_common',[.73,.67,.53]),('lime_merchant',[.82,.78,.65]),('lime_town',[.74,.74,.65])]:
 v=.025*large+.014*very+.014*medium+.009*fine
 h=.09*fine+.055*medium+.05*large
 c=np.array(base)[None,None,:]+v[:,:,None]
 save(n,c,.88+.014*large+.018*fine,h)
v=.045*large+.026*medium+.015*fine;save('stone',np.array([.47,.45,.39])[None,None,:]+v[:,:,None],.85+.04*medium,.14*fine+.1*medium+.04*large)
for n,base in [('wood_dark',[.21,.15,.105]),('wood_warm',[.39,.25,.15]),('wood_olive',[.27,.30,.20])]:
 g=noise(1,anis=(33,.9));grain=noise(1,anis=(5,1.6))
 c=np.array(base)[None,None,:]+(.038*g+.018*grain+.017*large+.007*fine)[:,:,None]
 save(n,c,.78+.055*g+.03*medium,.07*g+.06*grain+.035*fine)
for i,base in enumerate([[.51,.26,.17],[.44,.21,.14],[.56,.30,.19]]):
 v=.029*large+.02*medium+.013*fine
 save('clay'+str(i),np.array(base)[None,None,:]+v[:,:,None],.83+.04*medium,.1*medium+.08*fine)

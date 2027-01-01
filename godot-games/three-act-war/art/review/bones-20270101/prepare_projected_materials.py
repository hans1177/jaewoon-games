from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt
a=np.array(Image.open('bones.png').convert('RGB'))[:832].astype(float)
r,g,b=a.transpose(2,0,1);lum=(r+g+b)/3
masks={'iron':(lum<116)&(abs(r-g)<25)&(abs(g-b)<28)&(b>r-15),
 'bone':(r>g+10)&(g>b+11)&(r>120)&(lum>94),
 'teal':(g>r+10)&(b>r+8)&(lum<155),
 'leather':(r>g+8)&(g>b+6)&(lum<110)&(lum>35)}
for key,mask in masks.items():
    fill=np.empty_like(a)
    for lo,hi in [(0,605),(605,963),(963,1536)]:
        sub=a[:,lo:hi];m=mask[:,lo:hi]
        _,ix=distance_transform_edt(~m,return_indices=True)
        fill[:,lo:hi]=sub[ix[0],ix[1]]
    Image.fromarray(fill.astype('uint8')).save('projected_'+key+'.png')

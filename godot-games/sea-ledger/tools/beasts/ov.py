"""겹침 그림: python3 ov.py 종,종 out.png  (초록 = 맞음, 빨강 = 모자람, 파랑 = 넘침)"""
import beast as B,sys,numpy as np,warnings; warnings.filterwarnings('ignore')
from PIL import Image,ImageDraw
from multiprocessing import Pool
def one(n):
    s=dict(B.SPEC[n]); 
    if s.get('auto'): B.autoset(s)
    if n in B.SLICED: s['slice']=1
    J,P,N,v,t,nn,W,_=B.build(s); r=B.REF[s['ref']]; g,_=B.silhouette(s['ref']); x0=(r['chest'][0]+r['pelvis'][0])/2; X=x0-v[:,2]/r['m']; Y=r['g']-v[:,1]/r['m']; im=Image.new('1',(1000,500)); d=ImageDraw.Draw(im)
    for f in t: d.polygon([(X[i],Y[i]) for i in f],fill=1)
    a=np.array(im); o=np.full((500,1000,3),235,np.uint8); o[a&g]=(120,200,120); o[g&~a]=(230,60,60); o[a&~g]=(70,90,240); q=Image.fromarray(o); d=ImageDraw.Draw(q); sc=B.score(s,v,t); d.text((10,10),'%s %.3f head %.3f'%(n,*sc),fill=(0,0,0))
    for c,dd,H,Wd,bn,st,u in s.get('_sl',[]): d.point((x0-c[2]/r['m'],r['g']-c[1]/r['m']),fill=(0,0,0))
    return q,n,sc
if __name__=='__main__':
    ns=sys.argv[1].split(',')
    with Pool(2) as p: R=p.map(one,ns,chunksize=1)
    k=(len(R)+1)//2; T=Image.new('RGB',(2000,500*k))
    for i,(q,n,sc) in enumerate(R): T.paste(q,(i%2*1000,i//2*500)); print(n,'%.3f %.3f'%sc)
    T.save(sys.argv[2])

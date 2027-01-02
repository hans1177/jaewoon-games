# 원화 한 장에서 정면·옆·뒤를 스스로 나누고, 얼굴은 기준 크기(눈 290줄, 턱 540줄)로 맞춘다
import numpy as np,cv2
from scipy.ndimage import gaussian_filter1d,distance_transform_edt as edt
def mask(im,cut=42):
    c=np.concatenate([im[:12].reshape(-1,3),im[-12:].reshape(-1,3)]);a=im.astype(float);h,w=im.shape[:2];k=24
    sm=cv2.resize(im,(w//k,h//k),interpolation=cv2.INTER_AREA).astype(float);bg=np.median(c,0);m0=np.abs(sm-bg).sum(2)<60   # 배경이 고르지 않아도 되게 부드러운 배경판을 만든다
    i=edt(~m0,return_distances=False,return_indices=True);B=cv2.resize(cv2.GaussianBlur(sm[i[0],i[1]].astype(np.float32),(0,0),3),(w,h));m=(np.abs(a-B).sum(2)>cut).astype(np.uint8);m=cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((3,3)));m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((5,5)))
    return m>0,B
def split(im,n=3,cut=42,fill=False):
    m,B=mask(im,cut);
    if fill: c=np.zeros((m.shape[0]+2,m.shape[1]+2),np.uint8);c[1:-1,1:-1]=m;q=c.copy();cv2.floodFill(q,None,(0,0),1);m=m|(q[1:-1,1:-1]==0)
    cn,l,st,_=cv2.connectedComponentsWithStats(m.astype(np.uint8));o=sorted([i for i in range(1,cn)],key=lambda i:-st[i,4])[:n];o=sorted(o,key=lambda i:st[i,0])
    return [(st[i,0],st[i,1],st[i,0]+st[i,2],st[i,1]+st[i,3],l==i) for i in o],B
def eyes(a,f):
    hsv=cv2.cvtColor(a.astype(np.uint8),cv2.COLOR_RGB2HSV);H,W=f.shape;r=np.where(f.any(1))[0];y0,y1=r[0],r[-1];hh=y1-y0
    band=f[y0+int(.42*hh):y0+int(.52*hh)];xs=np.where(band.any(0))[0];cx=(xs[0]+xs[-1])/2;half=(xs[-1]-xs[0])/2
    sk=float(np.median(hsv[y0+int(.50*hh):y0+int(.66*hh),int(cx-half*.35):int(cx+half*.35),1]));wh=(hsv[...,1]<min(88.,sk*.66))&(hsv[...,2]>130)&f;   # 밝은 피부는 이마도 희어 보인다: 살색 진하기의 2/3 보다 옅어야 흰자
    wh[:y0+int(.28*hh)]=0;wh[y0+int(.60*hh):]=0;wh[:,:int(cx-half*.62)]=0;wh[:,int(cx+half*.62):]=0
    rs=gaussian_filter1d(wh.sum(1).astype(float),3);e=int(np.argmax(rs));q=wh[e-int(.03*hh):e+int(.03*hh)].sum(0)>0;L=[x for x in np.where(q)[0] if x<cx];R=[x for x in np.where(q)[0] if x>cx]
    ys=np.where(wh[e-int(.03*hh):e+int(.03*hh)])[0];return float(np.mean(ys)+e-int(.03*hh)),(L[0]+L[-1])/2,(R[0]+R[-1])/2,half
def chin(a,f,e,cx,d):
    lum=a.astype(float)@[.3,.59,.11];col=gaussian_filter1d(lum[:,int(cx-d*.45):int(cx+d*.45)].mean(1),d*.05);hp=gaussian_filter1d(col,d*.2)-col;a0,a1=int(e+d*1.45),int(e+d*2.4);mo=a0+int(np.argmax(hp[a0:a1]))
    # 턱: 가운데 줄의 밝기가 목 그림자로 뚝 떨어지는 곳(수염이면 수염이 끝나 살이 나오는 곳도 함께 본다)
    hsv=cv2.cvtColor(a.astype(np.uint8),cv2.COLOR_RGB2HSV);g=np.gradient(gaussian_filter1d(lum[:,int(cx-d*.3):int(cx+d*.3)].mean(1),d*.06));k0,k1=int(mo+d*.75),min(int(mo+d*2.3),len(g)-2);dark=col[int(mo+d*.9)]<105
    return mo,(k0+int(np.argmax(g[k0:k1])) if dark else k0+int(np.argmin(g[k0:k1])))
def normalize(path,out,fix={}):
    im=cv2.cvtColor(cv2.imread(path),cv2.COLOR_BGR2RGB);F,B=split(im);assert len(F)==3,'세 그림을 못 찾음'
    f=F[0];e,xl,xr,half=eyes(im,f[4]);cx=(xl+xr)/2;d=(xr-xl)/2;mo,ch=chin(im,f[4],e,cx,d);e=fix.get('eye',e);ch=fix.get('chin',ch)
    sc=(540-290)/(ch-e);H,W=824,2172;C=np.full((H,W,3),150,np.uint8);print('원화 맞추기: 눈 %.0f 턱 %.0f 배율 %.2f 눈 사이 %.0f'%(e,ch,sc,d*2*sc))
    s=F[1];sm=s[4];r0,r1=int(e+(ch-e)*.12),int(e+(ch-e)*.42);nose=max(np.where(sm[r])[0][-1] for r in range(r0,r1));bk=F[2];br=bk[4][int(e):int(e+(ch-e)*.25)];bx=np.where(br.any(0))[0];bcx=(bx[0]+bx[-1])/2
    for fig,src,dst in ((f,cx,382.),(s,nose,130+1768/1.5),(bk,bcx,1795.)):
        M=np.float32([[sc,0,dst-src*sc],[0,sc,390-e*sc]]);w=cv2.warpAffine(im,M,(W,H),flags=cv2.INTER_AREA if sc<1 else cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE);mk=cv2.warpAffine(fig[4].astype(np.uint8)*255,M,(W,H))>127
        C[mk]=w[mk]
    cv2.imwrite(out,cv2.cvtColor(C,cv2.COLOR_RGB2BGR));return out
if __name__=='__main__':
    import sys
    for k in sys.argv[1:]:
        normalize(k+'_head.png',k+'_norm.png');im=cv2.imread(k+'_norm.png')
        for y in (290,380,419,540): cv2.line(im,(0,y),(1420,y),(255,255,0),1)
        for x,y in ((382-68,290),(382+68,290),(130+1325/1.5,333),(130+1655/1.5,290),(130+1748/1.5,497),(130+1420/1.5,460)): cv2.circle(im,(int(x),int(y)),6,(0,0,255),2)
        cv2.imwrite(k+'_chk.png',im)

# 얼굴 원화에서 눈·코·입·턱·귀 줄을 스스로 찾아 기준 표를 그 비율로 옮긴다. 틀리면 설정의 anchors 로 고친다
import numpy as np,cv2
from scipy.ndimage import gaussian_filter1d
BASE={'cx':252+130,'eye':290,'eye_dx':68.5,'nose':380,'mouth':419,'chin':540,'ear_dx':207}   # 방패병 원화에서 잰 값(원본 점)
def find(img,fg,hair,box=(130,0,620,724)):
    x0,y0,x1,y1=box;a=img[y0:y1,x0:x1].astype(float);f=fg[y0:y1,x0:x1];hsv=cv2.cvtColor(a.astype(np.uint8),cv2.COLOR_RGB2HSV);lum=a@[.3,.59,.11]
    w=f.sum(1);xs=np.where(f[int(.35*(y1-y0)):int(.5*(y1-y0))].any(0))[0];cx=(xs.min()+xs.max())/2;half=(xs.max()-xs.min())/2
    wh=((hsv[...,1]<70)&(hsv[...,2]>175)&f);wh[:int(.25*(y1-y0))]=0;wh[int(.55*(y1-y0)):]=0
    n,lab,st,ce=cv2.connectedComponentsWithStats(wh.astype(np.uint8));c=[(st[i,4],ce[i]) for i in range(1,n) if st[i,4]>25 and abs(ce[i][0]-cx)<half*.52]
    L=[q for q in c if q[1][0]<cx];R=[q for q in c if q[1][0]>cx];mean=lambda Q:np.average([q[1] for q in Q],axis=0,weights=[q[0] for q in Q])
    o={'cx':cx+x0,'ear_dx':half}
    if L and R:
        l,r=mean(L),mean(R);o['eye']=(l[1]+r[1])/2+y0;e=int(o['eye']-y0)
        q=wh[e-22:e+22];ok=np.where(q.any(0))[0];bl=(hsv[...,0]>95)&(hsv[...,0]<125)&(hsv[...,1]>90)&f;bx=np.where(bl[e-18:e+18].sum(0)>5)[0]
        o['eye_dx']=(np.median(bx[bx>cx])-np.median(bx[bx<cx]))/2 if (bx>cx).any() and (bx<cx).any() else (r[0]-l[0])/2;d=o['eye_dx']
        col=gaussian_filter1d(lum[:,int(cx-d*.55):int(cx+d*.55)].mean(1),2);hp=gaussian_filter1d(col,14)-col
        a0,a1=int(e+d*1.45),int(e+d*2.35);o['mouth']=a0+int(np.argmax(hp[a0:a1]))+y0;b0,b1=int(e+d*.95),int(o['mouth']-y0-d*.3);o['nose']=b0+int(np.argmax(hp[b0:b1]))+y0
        m=int(o['mouth']-y0);g=np.gradient(gaussian_filter1d(col,4));k0,k1=int(m+d*1.0),min(int(m+d*2.6),len(g)-1);o['chin']=k0+int(np.argmin(g[k0:k1]))+y0
    return o
def fit(L,img,fg,hair,RC):
    got=find(img,fg,hair);use=dict(BASE)
    if RC.get('landmarks')=='auto': use.update(got)
    use.update(RC.get('anchors') or {})
    print('얼굴 자동 찾기(자동/기준):',' '.join('%s %.0f/%.0f'%(k,got.get(k,-1),BASE[k]) for k in BASE))
    if use==BASE: return L
    ro=np.array([0,BASE['eye'],BASE['nose'],BASE['mouth'],BASE['chin'],724])*1.5;rn=np.array([0,use['eye'],use['nose'],use['mouth'],use['chin'],724])*1.5;kx=use['ear_dx']/BASE['ear_dx'];ke=use['eye_dx']/BASE['eye_dx']
    return [(p,(fx*(ke if fx<160 else kx),sx,float(np.interp(r,ro,rn)))) for p,(fx,sx,r) in L]

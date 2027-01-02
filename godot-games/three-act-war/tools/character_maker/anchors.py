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
def profile(img,fg,hair):   # 옆모습 앞 윤곽, 귀 뒤 끝, 아래턱 폭
    s=fg.copy();s[:,:620]=False;s[:,1420:]=False;E=np.array([np.where(q)[0][-1] if q.any() else 0 for q in s],float);E=gaussian_filter1d(E,1.2)
    sk=s&~hair;lum=img.astype(float)@[.3,.59,.11];sk&=lum>105;band=sk[318:352];xs=np.where(band.sum(0)>18)[0];xs=xs if len(xs) else np.where(band.sum(0)>5)[0];xs=xs if len(xs) else np.array([json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'base_profile.json')))['ear']]);f=fg[:,:620];w=lambda y:np.ptp(np.where(f[y-2:y+3].any(0))[0])/2
    return E,float(xs[0]),[w(448),w(470),w(495)]
def brow(img,hair):   # 눈썹 덩어리의 윤곽을 딴다. 속눈썹과 붙은 칸은 잘라 내고, 앞머리에 가린 쪽은 반대쪽을 거울로
    lum=cv2.GaussianBlur(img,(0,0),.8).astype(float)@[.3,.59,.11];best=None
    for s in (1,-1):
        xs=382+s*np.arange(6,150);b=lum[206:283][:,xs]<100;n,l,st,ce=cv2.connectedComponentsWithStats(b.astype(np.uint8))
        for i in range(1,n):
            x,y,w,h,A=st[i]
            if y<=3 or w<50 or A<350 or x+w>=143: continue
            m=l==i;c=np.arange(x,x+w);U=[];D=[]
            for k in c: r=np.where(m[:,k])[0];g=np.where(np.diff(r)>1)[0];U.append(r[0]);D.append(r[g[0]] if len(g) else r[-1])
            U=np.array(U,float);D=np.array(D,float)+1;t=D-U;lim=np.median(t)*1.25;bad=t>lim
            if best is None or (~bad).sum()>best[0]: best=((~bad).sum(),c,U,np.where(bad,U+lim,D))
    if best is None or best[0]<30: return None
    _,c,U,D=best;U=gaussian_filter1d(U,2,mode='nearest')+206;D=gaussian_filter1d(D,2.5,mode='nearest')+206;q=np.linspace(0,len(c)-1,12).round().astype(int);X=(c[q]+6)*1.5
    return np.stack([-X,U[q]*1.5],1),np.stack([-X,D[q]*1.5],1)
UP0=np.array([[-26,383],[-60,366],[-110,345],[-155,333],[-180,362],[-197,383]],float);LO0=np.array([[-24,400],[-38,418],[-90,408],[-140,394],[-178,388],[-198,387]],float)
def fit(L,img,fg,hair,RC):
    got=find(img,fg,hair);use=dict(BASE);sheet=bool(RC['art'].get('face_sheet'))
    if RC.get('landmarks')=='auto': use.update(got)
    if sheet:
        use.update(eye=290,chin=540);lm=cv2.GaussianBlur(img,(0,0),1.5).astype(float)@[.3,.59,.11];hs=cv2.cvtColor(img,cv2.COLOR_RGB2HSV);P_=[]
        for sg in (1,-1):   # 눈동자 한가운데: 흰자 사이 어두운 덩어리
            xs=382+sg*np.arange(38,118);b=(lm[284:300][:,xs]<95);q=b.sum(0)*1.
            if q.sum()>40: P_.append((q*np.arange(38,118)).sum()/q.sum())
        if P_: use['eye_dx']=got['eye_dx']=float(np.clip(np.mean(P_),58,90))
        L=[(p,(fx,sx,r-(9 if p==(.025,.146,1.568) else 0))) for p,(fx,sx,r) in L]
    use.update(RC.get('anchors') or {})
    print('얼굴 자동 찾기(자동/기준):',' '.join('%s %.0f/%.0f'%(k,got.get(k,-1),BASE[k]) for k in BASE))
    EB=[(313,290,34,17),(450,290,34,17),(1222,287,26,19)]
    if not sheet and use==BASE: return L,0.,EB,(UP0,LO0)
    ro=np.array([0,BASE['eye'],BASE['nose'],BASE['mouth'],BASE['chin'],724])*1.5;rn=np.array([0,use['eye'],use['nose'],use['mouth'],use['chin'],724])*1.5;kx=use['ear_dx']/BASE['ear_dx'];ke=use['eye_dx']/BASE['eye_dx'];M=lambda r:float(np.interp(r,ro,rn))
    if not sheet: return [(p,(fx*(ke if fx<160 else kx),sx,M(r))) for p,(fx,sx,r) in L],0.,EB,(UP0,LO0)
    import json,os
    J=json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'base_profile.json')));E0=np.array(J['E']);E,ear,jw=profile(img,fg,hair);dE=(ear-J['ear'])*1.5;kj=[a/b for a,b in zip(jw,J['jw'])];print('옆모습: 귀 %+.0f, 턱 폭 %.2f %.2f %.2f'%(dE,*kj))
    O=[]
    for p,(fx,sx,r) in L:
        r2=M(r);e0=(E0[int(np.clip(r/1.5,0,723))]-130)*1.5;e1=(E[int(np.clip(r2/1.5,0,723))]-130)*1.5;t=np.clip((sx-1330)/max(e0-1330,60),0,1) if sx>1330 else 0
        if fx==0 and 270<r<806 and sx>1500: s2=sx+(e1-e0)
        elif sx>=1330 and r<800: s2=sx+dE*(1-t)+(e1-e0)*t
        elif r<800: s2=sx+dE
        else: s2=sx
        k=ke if fx<160 and r<520 else (kj[0] if r>600 and r<720 else (kj[2] if r>=720 and r<800 else (kx if fx>225 else (kx+kj[0])/2)))
        if p[0] in (.025,.013,.016,.012): k=1. if p[0]!=.025 else ke
        O.append((p,(fx*k,s2,r2)))
    ex=use['eye_dx'];se=next(s for p,(f,s,r) in O if p==(.031,.146,1.6435));EB=[(382-ex,290,36*ke,18),(382+ex,290,36*ke,18),(130+se/1.5-5,288,28,20)];b=brow(img,hair);print('눈썹:', '원화에서 땀' if b else '기본값');return O,dE,EB,(b or (UP0,LO0))

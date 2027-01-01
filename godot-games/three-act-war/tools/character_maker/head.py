# 원화에 맞춘 머리: armor.py 가 불러 쓴다(add, grid, vnorm, nz, B 공유)
import numpy as np,cv2
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter1d,map_coordinates,distance_transform_edt,minimum_filter1d,maximum_filter1d
S=.00037; Z=lambda r:1.515+(810-r)*S; DX=lambda sx:.05+(sx-1325)*S     # 눈금 사진 좌표(원본의 1.5배)
import sys,json
RC_=json.load(open(sys.argv[1]))
import sheets
PAD=100
if RC_['art'].get('face_sheet'):
    sheets.normalize(RC_['art']['face_sheet'],'norm_%s.png'%RC_['id'],RC_.get('face_fix',{}));img=cv2.cvtColor(cv2.imread('norm_%s.png'%RC_['id']),cv2.COLOR_BGR2RGB)
else: img=np.pad(cv2.cvtColor(cv2.imread(RC_['art']['face']),cv2.COLOR_BGR2RGB),((PAD,0),(0,0),(0,0)),mode='edge')
H_,W_=img.shape[:2]
bg=np.median(img[:60,:60].reshape(-1,3),0)
fg=np.abs(img.astype(float)-bg).sum(2)>48; fg=cv2.morphologyEx(fg.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)))>0
lum=img.astype(float)@[.3,.59,.11]; sat=img.max(2).astype(float)-img.min(2)
hair=fg&(lum<98)&(img[:,:,0]>=img[:,:,2]); hair=cv2.morphologyEx(hair.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((5,5)))>0
def fill(m,src=img):
    i=distance_transform_edt(~m,return_distances=False,return_indices=True);o=src[i[0],i[1]];b=cv2.GaussianBlur(o,(0,0),4);return np.where(m[...,None],o,b)
back_c=None
xs=np.where(fg[300+PAD:340+PAD,1500:].any(0))[0]+1500; back_c=(xs.min()+xs.max())/2; 
# 원본 그림 좌표
FX=lambda x:130+(378+x/S)/1.5; SX=lambda D:130+(1325+(D-.05)/S)/1.5; BX=lambda x:back_c-x/S/1.5; RY=lambda z:(810-(z-1.515)/S)/1.5+PAD
L=[ # x, 앞뒤, 높이  →  원화 정면 x, 옆면 x, 줄
 ((.0165,.137,1.634),(60,1628,440)),((.045,.126,1.637),(153,1592,432)),((.031,.146,1.6435),(103,1655,408)),((.031,.143,1.632),(103,1650,459)),
 ((.030,.150,1.655),(100,1690,385)),((.055,.128,1.655),(180,1590,375)),((0,.153,1.640),(0,1706,432)),((0,.156,1.658),(0,1713,385)),
 ((0,.176,1.601),(0,1768,543)),((.016,.153,1.599),(61,1690,548)),((0,.161,1.591),(0,1722,574)),((.012,.155,1.615),(36,1712,500)),
 ((0,.163,1.574),(0,1734,612)),((0,.155,1.568),(0,1726,628)),((.025,.146,1.568),(96,1655,633)),((0,.157,1.561),(0,1733,650)),((.013,.157,1.573),(45,1712,613)),((.013,.152,1.561),(45,1710,650)),
 ((0,.152,1.553),(0,1724,680)),((0,.154,1.540),(0,1749,745)),((0,.140,1.520),(0,1700,808)),((.025,.140,1.535),(95,1690,772)),((.022,.125,1.521),(80,1640,800)),
 ((.056,.078,1.548),(196,1420,690)),((.045,.108,1.538),(165,1560,755)),((.067,.085,1.60),(222,1450,560)),((.050,.128,1.605),(165,1590,545)),((.058,.110,1.575),(205,1560,620)),
 ((.083,.052,1.646),(275,1330,405)),((.068,.060,1.594),(232,1350,603)),((.088,.045,1.635),(308,1300,500)),((.070,.067,1.620),(226,1400,510)),((.083,.036,1.625),(285,1265,490)),
 ((0,.150,1.690),(0,1655,290)),((.045,.133,1.690),(150,1590,280)),((.068,.110,1.660),(212,1520,345)),((0,.060,1.748),(0,1380,95)),((0,-.044,1.67),(0,1030,390)),((.072,.03,1.68),(240,1230,330)),
 ((0,-.018,1.56),(0,1120,720)),((.057,.04,1.53),(222,1330,800)),((0,.095,1.51),(0,1560,845)),((.055,.03,1.56),(222,1300,720))]
import anchors
L,EAR_DX,EYE_BOX,BROW=anchors.fit(L,img[PAD:],fg[PAD:],hair[PAD:],RC_)
A=[];T=[]
for (x,d,z),(fx,sx,r) in L:
    for s in ((1,-1) if x>0 else (1,)): A.append([s*x,-d,z]);T.append([s*fx*S,-DX(sx),Z(r)])
for a in np.linspace(0,2*np.pi,12,endpoint=False): p=[.085*np.sin(a),-.03-.07*np.cos(a),1.462];A.append(p);T.append([p[0]*1.12,p[1]*1.05,p[2]])
A,ix=np.unique(np.array(A),axis=0,return_index=True);T=np.array(T)[ix]
rb=RBFInterpolator(A,T-A,kernel='linear',smoothing=1e-5); 
warp=lambda P:P+rb(P)
PAL_={};EYE_X=next(fx for (p,(fx,sx,r)) in L if p==(.031,.146,1.6435));EYE_SX=next(sx for (p,(fx,sx,r)) in L if p==(.031,.146,1.6435))
def ramp(im,RC):   # 머리색 바꾸기: 밝기만 남기고 정한 색 띠로
    q=(RC.get('palette') or {}).get('hair_ramp')
    if not q: return im
    l=im.astype(float)@[.3,.59,.11];return np.clip(np.stack([np.interp(l,np.linspace(14,112,len(q)),[c[i] for c in q]) for i in range(3)],-1),0,255).astype(np.uint8)
def build(add,grid,vnorm,nz,B,cloth,KX,RC,OUT,LITE,simp):
    HW={'head':1.}
    PAL_['hair_dark']=(RC.get('palette') or {}).get('hair_dark',[62,40,32])
    V,F,W=B['body'];hm=np.array([w.get('head',0)+w.get('neck_01',0) for w in W])
    keep=(V[:,2]>1.475)&(np.abs(V[:,0])<.13);Fh=F[keep[F].all(1)];u=np.unique(Fh);mp=-np.ones(len(V),int);mp[u]=np.arange(len(u));V0=V[u];Fh=mp[Fh];Wh=[W[i] for i in u]
    if LITE:V0,Fh,Wh=simp(V0,Fh,Wh,1300)
    V1=warp(V0);
    # 이음매가 벌어지지 않게 같은 자리끼리 법선 평균
    k=np.round(V0,5);_,inv=np.unique(k,axis=0,return_inverse=True);inv=inv.ravel();n=vnorm(V1,Fh);a=np.zeros((inv.max()+1,3));np.add.at(a,inv,n);N=nz(a[inv])
    if (N*(V1-[0,-.05,1.65])).sum()<0:Fh=Fh[:,::-1];N=-N
    uf=np.stack([FX(V1[:,0])/W_,RY(V1[:,2])/H_],1);us=np.stack([SX(-V1[:,1])/W_,RY(V1[:,2])/H_],1)
    ear=(np.abs(V0[:,0])>.0685)&(V0[:,2]>1.59)&(V0[:,2]<1.66)&(-V0[:,1]<.075);us[:,1]=np.where(ear,np.maximum(us[:,1],(428/1.5+PAD)/H_),us[:,1]);us[:,0]=np.where(ear,np.clip(us[:,0],(130+(1282+EAR_DX)/1.5)/W_,(130+(1385+EAR_DX)/1.5)/W_),us[:,0])
    w=np.clip((np.abs(N[:,0])-.50)/.30,0,1); D=-V1[:,1]; w=np.maximum(w,np.clip((.115-D)/.03,0,1)); w=np.where((np.abs(V0[:,0])>.066)&(V0[:,2]>1.59)&(V0[:,2]<1.65)&(-V0[:,1]<.075),1,w); w[D>.165]*=.15
    col=np.stack([1-w,np.ones(len(w)),np.ones(len(w))],1)
    FS=RC.get('face_shape',{})
    def reshape(V):   # 그림 좌표는 그대로 두고 생김새만 조금 바꾼다
        V=V.copy();z=V[:,2];s=lambda a,b:(lambda q:q*q*(3-2*q))(np.clip((z-a)/(b-a),0,1));ey=1.654;f=np.clip((-V[:,1]-.03)/.06,0,1)
        V[:,0]*=1+(FS.get('jaw',1)-1)*(1-s(1.50,1.64))*s(1.47,1.51)+(FS.get('wide',1)-1)*s(1.52,1.60)
        low=np.clip((ey-z)/.14,0,1)*s(1.49,1.53);V[:,2]-=(FS.get('long',1)-1)*.14*low*f
        nz_=np.exp(-((z-1.60)/.030)**2)*np.exp(-(V[:,0]/.024)**2)*(V[:,1]<-.14);V[:,1]-=(FS.get('nose',1)-1)*.040*nz_;V[:,0]*=1+(FS.get('nose_wide',1)-1)*nz_;return V
    add('face',reshape(V1)*KX,Fh,Wh,uf,N,uv2=us,col=col)
    # 눈알
    e,ef,_=B['eyes'];
    for s in (1,-1):
        m=e[:,0]*s>0;c=e[m].mean(0);Fe=ef[m[ef].all(1)];u=np.unique(Fe);mp=-np.ones(len(e),int);mp[u]=np.arange(len(u))
        ce=np.array([s*EYE_X*S,-(DX(EYE_SX)-.0195),Z(434)]);P0=(e[u]-c)*1.42+ce;n=nz(P0-ce);ff=mp[Fe]
        if (np.cross(P0[ff[:,1]]-P0[ff[:,0]],P0[ff[:,2]]-P0[ff[:,0]])*n[ff[:,0]]).sum()<0:ff=ff[:,::-1]
        uv=np.stack([(P0[:,0]-ce[0])/.0405+.5,.5-(P0[:,2]-ce[2])/.0405],1);add('eye',P0*KX,ff,HW,uv,n)
    # 얼굴 그림: 눈 자리를 살빛으로 메운다
    face=img.copy();mk=np.zeros((H_,W_),np.uint8)
    for cx,cy,rx,ry in EYE_BOX: cv2.ellipse(mk,(int(cx),int(cy)+PAD),(int(rx),int(ry)),0,0,360,255,-1)
    face=cv2.inpaint(cv2.cvtColor(face,cv2.COLOR_RGB2BGR),mk,7,cv2.INPAINT_TELEA);face=cv2.cvtColor(face,cv2.COLOR_BGR2RGB)
    er=cv2.erode(fg.astype(np.uint8),np.ones((5,5)))>0;face=fill(er,face)
    if RC['art'].get('face_sheet'):   # 이마에 드리운 앞머리 그림은 살빛으로(머리카락은 입체가 따로 있다)
        by=int(np.min(BROW[0][:,1])/1.5)+PAD;bi=int(np.max(BROW[1][:,1])/1.5)+PAD;fh=np.zeros((H_,W_),np.uint8);hd_=cv2.dilate((lum<135).astype(np.uint8),np.ones((7,7)))>0;yy_,xx_=np.mgrid[:H_,:W_]
        fh[hd_&(np.abs(xx_-382)<118)&(yy_<by-3)&(yy_>by-120)]=255;fh[hd_&(xx_>1120+EAR_DX/2)&(xx_<1290)&(yy_<by-3)&(yy_>by-120)]=255;ok_=(~hd_)&er&(yy_>by-125)&(yy_<by-2)&((np.abs(xx_-382)<100)|((xx_>1150)&(xx_<1275)))
        if ok_.sum()>300: sk_=np.median(face[ok_],0);a_=cv2.GaussianBlur((fh>0).astype(np.float32),(0,0),4)[...,None];face=(face*(1-a_)+sk_*a_).astype(np.uint8)
    if (RC.get('palette') or {}).get('hair_ramp'): yy_,xx_=np.mgrid[:H_,:W_];yy_=yy_-PAD;ok_=np.where(xx_<700,(yy_<277)|(np.abs(xx_-382)>122),(yy_<277)|(xx_<1115));hm_=cv2.GaussianBlur((hair&ok_).astype(np.float32),(0,0),1.5)[...,None];face=(face*(1-hm_)+ramp(face,RC)*hm_).astype(np.uint8)
    bd=float(RC['parts'].get('hair',{}).get('beard',0))   # 수염 자국~짧은 수염: 턱과 코 밑을 어둡게
    if bd>0:
        yy,xx=np.mgrid[:H_,:W_].astype(np.float32);yy=yy-PAD;fm=np.zeros((H_,W_),np.float32);rows=lambda y:np.clip((y-392)/40,0,1)
        u=np.abs(xx-382)/150;jaw=np.clip((yy-(372+70*np.clip(1-u,0,1)))/22,0,1)*np.clip((560-yy)/18,0,1)*(xx<700);mus=np.exp(-((yy-396)/13)**2)*np.clip(1.15-np.abs(xx-382)/72,0,1)*(xx<700);lip=np.exp(-((yy-421)/12)**4)*np.clip(1.2-np.abs(xx-382)/62,0,1)*(xx<700)
        sx_=(xx-1160)/130;js=np.clip((yy-(330+105*np.clip((xx-1085)/190,0,1)))/20,0,1)*np.clip((548-yy)/16,0,1)*np.clip((xx-1055)/16,0,1)*(xx>900);ls=np.exp(-((yy-421)/12)**4)*np.clip((xx-1228)/12,0,1);ms=np.exp(-((yy-396)/13)**2)*np.clip((xx-1222)/12,0,1)
        k=np.clip(np.maximum(jaw,mus)*(1-.9*lip)+np.maximum(js,ms)*(1-.9*ls),0,1);rg=np.random.default_rng(3).normal(size=(H_,W_)).astype(np.float32);rg=cv2.GaussianBlur(rg,(0,0),sigmaX=.9,sigmaY=2.6);rg/=rg.std();hcol=np.array(PAL_[ 'hair_dark'],np.float32);k=cv2.GaussianBlur(k.astype(np.float32),(0,0),3)*bd;face=np.clip(face*(1-k[...,None])+(hcol*(1+.22*rg[...,None]))*k[...,None],0,255).astype(np.uint8)
    cv2.imwrite(OUT+'brow.png',cv2.cvtColor(face,cv2.COLOR_RGB2BGR))   # 눈썹은 따로 만든 입체가 이 그림을 쓴다
    bm_=np.zeros((H_,W_),np.uint8);up,lo=BROW;ys_=np.r_[up[:,1],lo[:,1]]/1.5+PAD;xs_=-np.r_[up[:,0],lo[:,0]]/1.5;y0_,y1_=int(ys_.min()-6),int(ys_.max()+5);x0_,x1_=int(xs_.min()-7),int(xs_.max()+7);bm_[y0_:y1_,382-x1_:382-x0_]=255;bm_[y0_:y1_,382+x0_:382+x1_]=255;bm_[y0_:y1_,int(SX(-np.interp(x1_*S*1.5,[0,1],[0,0])) if False else 1160+EAR_DX/3):1280]=255;bm_=cv2.bitwise_and(bm_,cv2.dilate(((lum<128)).astype(np.uint8)*255,np.ones((9,9))));face=cv2.inpaint(face,bm_,9,cv2.INPAINT_TELEA);sm_=cv2.GaussianBlur(face,(0,0),5);bk_=cv2.GaussianBlur((bm_>0).astype(np.float32),(0,0),3)[...,None];face=(face*(1-bk_)+sm_*bk_).astype(np.uint8)
    cv2.imwrite(OUT+'face.png',cv2.cvtColor(face,cv2.COLOR_RGB2BGR))
    # 눈동자 그림
    E=np.zeros((256,256,3),np.float32);yy,xx=np.mgrid[:256,:256];r=np.hypot(xx-128,yy-128)/256*.0405
    E[:]=(238,228,222);E*=np.clip(1.06-np.clip((110-yy)/110,0,1)*.55,0,1)[...,None];an=np.arctan2(yy-128,xx-128)
    ir=.0102;m=r<ir;base=np.array((RC.get('palette') or {}).get('iris',[38,98,178]),float)*(.72+.55*np.clip((yy-100)/90,0,1))[...,None]*(1+.10*np.sin(an*23))[...,None];E[m]=base[m];E[(r<ir)&(r>ir*.86)]=np.array((RC.get('palette') or {}).get('iris',[38,98,178]))*.40;E[r<ir*.47]=(8,9,16);E[np.hypot(xx-112,yy-108)<9]=(250,250,255)
    cv2.imwrite(OUT+'eye.png',cv2.cvtColor(np.clip(cv2.GaussianBlur(E,(0,0),1),0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
    # 눈썹: 원화 윤곽 그대로 도톰하게
    hv=V1;from scipy.spatial import cKDTree;tr=cKDTree(hv[:,[0,2]][hv[:,1]<-.12]);hf=hv[hv[:,1]<-.12]
    for s in (1,-1):
        G=[];U=[];n_=22;t=np.linspace(0,1,n_);ui=lambda q:np.stack([np.interp(t*(len(q)-1),range(len(q)),q[:,0]),np.interp(t*(len(q)-1),range(len(q)),q[:,1])],1);a_,b_=ui(up),ui(lo)
        for v,h in ((0,-.001),(.12,.0055),(.35,.0078),(.65,.0078),(.9,.005),(1,-.001)):
            p=a_*(1-v)+b_*v;x=-p[:,0]*S;z=Z(p[:,1]);d,i=tr.query(np.stack([x,z],1),k=6);y=hf[i,1].min(1)-.0012;G.append(np.stack([x*s,y-h*np.interp(t,[0,.06,.85,1],[.5,1,1,.3])-.0008,z],1));U.append(np.stack([(130+(378-s*x/S)/1.5)/W_ if False else (130+(378+s*x/S)/1.5)/W_,(p[:,1]/1.5+PAD)/H_],1))
        G=np.array(G).reshape(-1,3);f=grid(6,n_);n=vnorm(G,f)
        if n[:,1].sum()>0:f=f[:,::-1];n=-n
        G=reshape(G)*[1,1,1]+[0,0,FS.get('brow_up',0.)];G[:,2]-=(np.abs(G[:,0])-.035)*FS.get('brow_soft',0.);add('brow',G*KX,f,HW,np.array(U).reshape(-1,2),n)
    # ===== 머리카락 =====
    hc=np.array([0,-.060,1.665]);hfill=fill(cv2.erode(hair.astype(np.uint8),np.ones((3,3)))>0)
    sm=hfill.astype(np.float32)
    def radial(mask,cx,cz,sgn):  # 가운데에서 바깥 윤곽까지(세운 가닥은 깎는다)
        R=[]
        for a in np.linspace(-np.pi,np.pi,180,endpoint=False):
            t=np.arange(40,330.);X=(cx+sgn*np.sin(a)*t).astype(int);Y=(cz-np.cos(a)*t).astype(int);ok=(X>=0)&(X<W_)&(Y>=0)&(Y<H_);h=np.zeros(len(t),bool);h[ok]=mask[Y[ok],X[ok]];q=np.where(h)[0];R.append(t[q[-1]] if len(q) else 40)
        R=np.array(R);fine=RC_['parts'].get('hair',{}).get('locks')=='auto';k=(5,3,1.5) if fine else (13,9,3);R=maximum_filter1d(minimum_filter1d(R,k[0],mode='wrap'),k[1],mode='wrap');return gaussian_filter1d(R,k[2],mode='wrap')*1.5*S
    m1=fg.copy();m1[:,620:]=0;m1[int(RY(1.655)):,:]=0;m2=hair.copy();m2[:,:620]=0;m2[:,1420:]=0
    rf=radial(m1,FX(0),RY(hc[2]),1);rs=radial(m2,SX(-hc[1]),RY(hc[2]),1);ag=np.linspace(-np.pi,np.pi,180,endpoint=False)
    def hull(v):
        x,d,z=v[...,0],-v[...,1],v[...,2];a=np.interp(np.arctan2(x,z),ag,rf,period=2*np.pi);b=np.interp(np.arctan2(d,z),ag,rs,period=2*np.pi)
        lowf=np.clip((-z-.05)/.3,0,1);a=a*(1-lowf)+.100*lowf
        return ((x*x+z*z/2)/a**2+(d*d+z*z/2)/b**2)**-.5
    nt,npn=(13,36) if LITE else (34,104);az=np.linspace(0,2*np.pi,npn,endpoint=False);G=np.zeros((nt,npn,3))
    X1=V1[np.array([w.get('head',0)>.5 for w in Wh])&~((np.abs(V0[:,0])>.0725)&(V0[:,2]>1.585)&(V0[:,2]<1.665)&(-V0[:,1]<.08))]-hc;Xn=nz(X1);Xl=np.linalg.norm(X1,axis=1)
    def skin(v):
        c=Xn@v;q=c>.985;return Xl[q].max() if q.any() else .09
    # 머리 선: 앞(0)→뒤(π). 이마는 V자, 귀 앞뒤는 원화대로
    hx=np.radians([0,14,30,44,58,72,84,97,112,130,155,180]);hz=np.radians([46,52,57,55,62,80,97,99,110,122,128,130]);
    for k_,a in enumerate(az):
        aa=abs((a+np.pi)%(2*np.pi)-np.pi);low=np.interp(aa,hx,hz)
        for i in range(nt):
            t=i/(nt-1);ph=max(.01,low*t);v=np.array([np.sin(ph)*np.sin(a),-np.sin(ph)*np.cos(a),np.cos(ph)]);r=max(hull(v)*.985,skin(v)+.010);edge=np.clip((1-t)/(.07 if aa<1.0 else .15),0,1);r=(skin(v)+.002)*(1-edge**.6)+r*edge**.6;G[i,k_]=hc+v*r
    G[1:-1]=gaussian_filter1d(gaussian_filter1d(G,.9,axis=1,mode='wrap'),.7,axis=0,mode='nearest')[1:-1]
    Vh=G.reshape(-1,3);Fhh=grid(nt,npn,True);n=vnorm(Vh,Fhh)
    if ((Vh-hc)*n).sum()<0:Fhh=Fhh[:,::-1];n=-n
    RELIEF=True
    # 세 방향 그림을 한 장으로 굽는다
    TH,TW=768,1536;gi=np.linspace(0,nt-1,TH);gj=np.linspace(0,npn,TW,endpoint=False);Gw=np.concatenate([G,G[:,:1]],1);Nw=n.reshape(nt,npn,3);Nw=np.concatenate([Nw,Nw[:,:1]],1)
    mg=np.meshgrid(gi,gj,indexing='ij');P=np.stack([map_coordinates(Gw[...,c],mg,order=1,mode='nearest') for c in range(3)],-1);Nn=nz(np.stack([map_coordinates(Nw[...,c],mg,order=1,mode='nearest') for c in range(3)],-1))
    smp=lambda x,y:cv2.remap(sm,x.astype(np.float32),y.astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
    a=smp(FX(P[...,0]),RY(P[...,2]));b=smp(SX(-P[...,1]),RY(P[...,2]));c=smp(BX(P[...,0]),RY(P[...,2]))
    wa=np.clip(-Nn[...,1]-.25,0,1)**2;wb=np.clip(np.abs(Nn[...,0])*.95+np.clip(Nn[...,2],0,1)*.55-.1,0,1)**2;wc=np.clip(Nn[...,1]-.25,0,1)**2;s_=wa+wb+wc+1e-5
    T_=(a*wa[...,None]+b*wb[...,None]+c*wc[...,None])/s_[...,None];cv2.imwrite(OUT+'hair.png',cv2.cvtColor(ramp(np.clip(T_,0,255).astype(np.uint8),RC),cv2.COLOR_RGB2BGR))
    lu=cv2.GaussianBlur(T_.mean(-1).astype(np.float32),(0,0),9);lu=lu-cv2.GaussianBlur(lu,(0,0),70);hh=lu[(np.linspace(0,TH-1,nt)).astype(int)][:,(np.arange(npn)*TW/npn).astype(int)];ed=np.clip(np.minimum(np.arange(nt)/3,(nt-1-np.arange(nt))/4),0,1)[:,None];Vh=Vh+n*(np.clip(hh*.00030,-.005,.006)*ed).reshape(-1,1);n=vnorm(Vh,Fhh)
    uv=np.stack([np.tile(np.arange(npn)/npn,nt),np.repeat(np.arange(nt)/(nt-1),npn)],1)
    V2=np.concatenate([Vh.reshape(nt,npn,3),Vh.reshape(nt,npn,3)[:,:1]],1).reshape(-1,3);N2=np.concatenate([n.reshape(nt,npn,3),n.reshape(nt,npn,3)[:,:1]],1).reshape(-1,3);U2=np.stack([np.tile(np.arange(npn+1)/npn,nt),np.repeat(np.arange(nt)/(nt-1),npn+1)],1);F2=grid(nt,npn+1)
    f=np.cross(V2[F2[:,1]]-V2[F2[:,0]],V2[F2[:,2]]-V2[F2[:,0]])
    if (f*N2[F2[:,0]]).sum()<0:F2=F2[:,::-1]
    add('hair',V2*KX,F2,HW,U2,N2)
    # 결 그림(가닥용): 원화 뒷머리에서
    q=hfill[150+PAD:330+PAD,int(back_c)-95:int(back_c)+95];cv2.imwrite(OUT+'strand.png',cv2.cvtColor(ramp(cv2.resize(q,(512,512),interpolation=cv2.INTER_CUBIC),RC),cv2.COLOR_RGB2BGR))
    def lock(pts,w0,sd=0,thick=.42,sink=.35):
        pts=np.array(pts,float);NR=6 if LITE else 11;t=np.linspace(0,1,NR);tt=np.linspace(0,1,len(pts));from scipy.interpolate import CubicSpline as CS
        p=CS(tt,pts)(t);T=nz(np.gradient(p,axis=0));O=nz(p-hc);X=nz(np.cross(T,O));O=np.cross(X,T);wd=w0*np.interp(t,[0,.25,.6,.85,1],[.72,1,.82,.42,.01])
        prof=np.array([[-1,-.25],[-.62,.55],[-.12,1.0],[.45,.70],[1,-.25],[.3,-.8],[-.4,-.8]]);g=p[:,None]+wd[:,None,None]*(prof[None,:,:1]*X[:,None]+prof[None,:,1:]*thick*O[:,None]);V=g.reshape(-1,3);k=len(prof);f=grid(NR,k,True);n=vnorm(V,f);cc=np.repeat(p,k,0)
        if ((V-cc)*n).sum()<0:f=f[:,::-1];n=-n
        u=np.tile(np.array([0,.2,.42,.62,.85,.9,.95])*.34+((sd*.37)%.62),NR);vv=np.repeat(t*.9+.05,k);sh=np.repeat(np.interp(t,[0,.3,1],[.62,1,1.12]),k)[:,None]*np.tile(np.array([.72,1,1.12,1,.72,.6,.6]),NR)[:,None]
        add('lock',V*KX,f,HW,np.stack([u,vv],1),n,col=np.repeat(sh,3,1))
    def on(az_,ph_,h=0.):
        a,ph=np.radians(az_),np.radians(ph_);v=np.array([np.sin(ph)*np.sin(a),-np.sin(ph)*np.cos(a),np.cos(ph)]);return hc+v*(max(hull(v),skin(v)+.01)+h)
    f3=lambda fx,sx,r:np.array([(fx)*S,-DX(sx),Z(r)])
    import os
    if os.environ.get('NOLOCK'): return V1
    k=0
    if RC['parts'].get('hair',{}).get('locks',True)=='auto':
        if not RC['parts']['hair'].get('tufts'): return V1   # 겉면 자체가 원화 윤곽을 따르므로 가닥은 꼭 필요할 때만
        hb=hair.copy();kk=0;n_,l_,st_,_=cv2.connectedComponentsWithStats(cv2.erode(hb.astype(np.uint8),np.ones((3,3))));hb=np.isin(l_,[i for i in range(1,n_) if st_[i,4]>9000])&(np.mgrid[:H_,:W_][0]<PAD+330)   # 머리 덩어리만(눈썹·수염 빼고)
        air=cv2.dilate((~fg).astype(np.uint8),np.ones((9,9)))>0
        def tufts(M,rad,view):
            o=cv2.morphologyEx(M.astype(np.uint8),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*rad+1,2*rad+1)))>0;q=(M&~o).astype(np.uint8);n,l,st,_=cv2.connectedComponentsWithStats(q);R=[]
            near=cv2.dilate(o.astype(np.uint8),np.ones((5,5)))>0
            for i in range(1,n):
                if st[i,4]<55: continue
                c=l==i;b=np.argwhere(c&near)[:,::-1].astype(float);pt=np.argwhere(c)[:,::-1].astype(float)
                if len(b)<4: continue
                bc=b.mean(0);tip=pt[np.argmax(((pt-bc)**2).sum(1))];ln=np.linalg.norm(tip-bc);wd=min(st[i,4]/max(ln,1)*1.25,ln*1.1)
                if ln>17 and wd>8 and air[int(tip[1]),int(tip[0])]: R.append((ln,bc,tip,wd))
            return sorted(R,key=lambda r:-r[0])[:9]
        fm=hb.copy();fm[:,620:]=False;sm2=hb.copy();sm2[:,:620]=False;sm2[:,1420:]=False;zpx=lambda y:Z((y-PAD)*1.5)
        def grow(bc,tip,wd,to3,k,view='f'):
            d=(tip-bc)/np.linalg.norm(tip-bc);L_=np.linalg.norm(tip-bc);c2=(bc+tip)/2;cen=np.array([382. if view=='f' else 130+1290/1.5,RY(hc[2])]);rd=(cen-bc)/np.linalg.norm(cen-bc);d2=d*.75-rd*-.55;d2/=np.linalg.norm(d2);b0=bc-d2*-1*max(L_*1.1,34)*-1 if False else bc+(rd*.45-d*.9)*max(L_*.9,30);P2=[to3(b0,-.014),to3((b0+bc)/2+rd*-2,-.002),to3(bc+(tip-bc)*.45,.001),to3(tip,.002)];lock(P2,max(wd*.80,11)*1.5*S,k,.50)
        cxp,czp=FX(0),RY(hc[2])
        for ln,bc,tip,wd in tufts(fm,13,'f'):
            if tip[1]>RY(1.60): continue
            def to3(p,h_):   # 정면 그림의 점 → 머리 겉면. 이마 쪽 가닥은 앞으로, 윤곽 가닥은 정수리 선으로
                x=(p[0]-382)*1.5*S;z=zpx(p[1]);v=nz(np.array([x,0,z-hc[2]]));r0=hull(v);rr=np.hypot(x,z-hc[2]);inside=np.clip(1-rr/max(r0,1e-3),0,1);y=-np.sqrt(max(0.,1-min(rr/max(r0,1e-3),1)**2))*.115-(.035 if z>hc[2]+.02 else .0);q=hc+np.array([x,y,z-hc[2]]);u=nz(q-hc);return q+u*h_
            grow(bc,tip,wd,to3,kk);kk+=1
        for ln,bc,tip,wd in tufts(sm2,13,'s'):
            for s in (1,-1):
                off=.012+.020*((kk*7)%3)
                def to3(p,h_): q=np.array([s*off,-DX((p[0]-130)*1.5),zpx(p[1])]);return q+nz(q-hc)*h_
                grow(bc,tip,wd*.9,to3,kk,'s')
                kk+=1
        return V1
    if not RC['parts'].get('hair',{}).get('locks',True): return V1
    for pts,w in [   # 정면 원화에서 튀어나온 가닥들
        ([f3(95,1640,200),f3(108,1700,130),f3(92,1690,70),f3(10,1650,14)],.030),
        ([f3(30,1660,180),f3(-10,1690,105),f3(-80,1650,62),f3(-170,1590,46)],.030),
        ([f3(-90,1640,170),f3(-150,1650,120),f3(-215,1590,135),f3(-292,1510,176)],.026),
        ([f3(-150,1600,190),f3(-215,1590,190),f3(-275,1530,260),f3(-345,1440,366)],.024),
        ([f3(140,1640,150),f3(200,1640,118),f3(255,1590,160),f3(292,1530,258)],.027),
        ([f3(190,1590,190),f3(240,1560,210),f3(285,1500,280),f3(305,1440,378)],.022)]: lock(pts,w,k,.34);k+=1
    def tip(az,sx,r,w,rise,back):   # 옆 원화에서 튀어나온 끝: 겉면에서 시작해 끝만 든다
        for s in ((1,-1) if az<172 else (1,)):
            T_=f3(0,sx,r);v=nz(T_-hc);ph=np.degrees(np.arccos(v[2]));e=[on(s*az0,ph0,h) for az0,ph0,h in ((az-back,ph-rise,-.022),(az-back*.6,ph-rise*.6,-.012),(az-back*.25,ph-rise*.22,-.001),(az,ph,.020))];lock(e,w,k_[0],.30);k_[0]+=1
    k_=[k]
    for a in [(168,1078,215,.019,26,6),(176,985,372,.020,26,3),(150,1000,350,.018,24,12),(166,1012,512,.018,24,4),(174,1106,668,.016,20,3)]: tip(*a)
    return V1

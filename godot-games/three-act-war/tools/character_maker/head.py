import os
# 원화에 맞춘 머리: armor.py 가 불러 쓴다(add, grid, vnorm, nz, B 공유)
import numpy as np,cv2
from scipy.spatial import cKDTree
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
def find_ear():   # 앞 그림에서 귀의 높이와 튀어나온 폭, 옆 그림에서 귀의 앞뒤를 잰다(정규화 그림의 점)
    hs_=cv2.cvtColor(img,cv2.COLOR_RGB2HSV);sk=fg&(lum>135)&(hs_[...,0]<25)&~hair;so_=cv2.morphologyEx(sk.astype(np.uint8),cv2.MORPH_OPEN,np.ones((9,9)));sn_,sl_,ss_,_=cv2.connectedComponentsWithStats(so_);skS=(so_>0)&(ss_[sl_,4]>900)&(sl_>0);e0=290+PAD;R=[]
    for s_ in (1,-1):
        ex=np.array([max([(x-382)*s_ for x in np.where(sk[r_,:620])[0] if (x-382)*s_>0] or [0]) for r_ in range(e0-60,e0+190)],float);ex=gaussian_filter1d(ex,1.5);mx=ex[20:150].max();ck=np.median(ex[170:190]);th=ck+(mx-ck)*.42;on=np.where(ex[:170]>th)[0];pk=int(np.argmax(ex[20:150]))+20
        a=pk
        while a>0 and ex[a-1]>th: a-=1
        b=pk
        while b<185 and ex[b+1]>ck+(mx-ck)*.16: b+=1
        R.append((a+e0-60,b+e0-60,mx,ck))
    top=min(q[0] for q in R);bot=max(q[1] for q in R);out_=np.mean([q[2] for q in R]);ck=np.mean([q[3] for q in R])
    # 옆: 귀 높이 줄들에서 머리카락 바로 앞까지가 귀 뒤쪽, 구레나룻 뒤쪽이 귀 앞쪽
    hb=face_hb();bk=[];fr=[];cx=int(SX(-.0)) ;mid=range(int(top+(bot-top)*.15),int(top+(bot-top)*.6))
    for r_ in mid:
        row=skS[r_,620:1420];x=np.where(row)[0]+620;x=x[(x>SX(-.09))&(x<SX(.07))]
        if len(x)>6: bk.append(x.min())
        h_=np.where(hb[r_,620:1420])[0]+620;h_=h_[(h_>(x.min() if len(x)>6 else 1e9)+30)&(h_<SX(.09))]
        if len(h_)>2: fr.append(h_.min())
    if os.environ.get('HDBG'): print('귀 줄',top,bot,'뒤',bk[::6],'앞',fr[::6],'기준 뒤',SX(-.055),SX(.0))
    if len(bk)<5: return None
    back=float(np.percentile(bk,15));front=float(np.median(fr)) if len(fr)>3 else back+(bot-top)*.62
    front=min(front,back+(bot-top)*.80);front=max(front,back+(bot-top)*.50);return top,bot,out_,ck,back,front
def face_hb():   # 머리 덩어리만(눈썹·수염 빼고)
    n_,l_,st_,_=cv2.connectedComponentsWithStats(cv2.morphologyEx(hair.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))));HB=np.isin(l_,[i for i in range(1,n_) if st_[i,4]>6000]);yy_,xx_=np.mgrid[:H_,:W_];HB&=~((xx_<620)&(yy_>PAD+345));HB&=~((xx_>SX(.045))&(xx_<1420)&(yy_>PAD+372));return cv2.morphologyEx(HB.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((7,7)))>0
def HPEAR(RC): return RC.get('parts',{}).get('hair',{}).get('new_ear',True)
def ball(P,LITE):   # 앞쪽 조각뿐인 기본 눈알 → 같은 자리·같은 크기의 둥근 공
    A=np.c_[2*P,np.ones(len(P))];x=np.linalg.lstsq(A,(P**2).sum(1),rcond=None)[0];c=x[:3];R=float(np.sqrt(max(x[3]+c@c,1e-8)));nt,na=(5,12) if LITE else (16,36);th=np.linspace(0,np.radians(118),nt);an=np.linspace(0,2*np.pi,na,endpoint=False);V=[[0,-1.,0]]+[[np.sin(t)*np.cos(a),-np.cos(t),np.sin(t)*np.sin(a)] for t in th[1:] for a in an];F=[[0,1+b,1+(b+1)%na] for b in range(na)]
    for i in range(nt-2):
        for b in range(na): p,q,r_,s_=1+i*na+b,1+i*na+(b+1)%na,1+(i+1)*na+b,1+(i+1)*na+(b+1)%na;F+=[[p,r_,s_],[p,s_,q]]
    V=np.array(V);return c+V*R,np.array(F),V,c,R
EYE_RIM=[.976];FIT_={}
def OWNEAR(RC): return HPEAR(RC) and RC.get('face_shape',{}).get('own_ear',True)
def ear_outline(EAR):   # 원화 옆 그림에서 귀 바깥선: 가운데에서 쏜 선마다 밝음→어두움이 가장 뚜렷한 자리를 매끈하게 잇는다(한 바퀴 최적 경로)
    top,bot,_,_,bk,fr=EAR;cm=bk+(fr-bk)*.42;tt_=[]
    Lr=cv2.GaussianBlur(img.astype(np.float32),(0,0),1.)
    for c_ in np.linspace(cm-(fr-bk)*.14,cm+(fr-bk)*.14,9).astype(int):   # 옆 그림에서 귀 꼭대기: 위로 올라가며 머리카락이 이어지는 첫 자리
        k_=int((top+bot)/2);run=0
        while k_>top-(bot-top)*.5 and run<5: h_=(Lr[k_,c_]@[.3,.59,.11]<98) and (Lr[k_,c_,0]-Lr[k_,c_,2]<58);run=run+1 if h_ else 0;k_-=1
        if run>=5: tt_.append(k_+5)
    if len(tt_)>3: top=min(top,float(np.median(tt_)))
    cx,cy=(bk+fr)/2,(top+bot)/2;a,b=(fr-bk)/2,(bot-top)/2;L=cv2.GaussianBlur(img.astype(np.float32)@np.array([.3,.59,.11],np.float32),(0,0),1.2);NA,NR=180,56;th=np.linspace(-np.pi,np.pi,NA,endpoint=False);q=np.linspace(.55,1.12,NR)
    X=cx+np.cos(th)[:,None]*q[None]*a;Y=cy+np.sin(th)[:,None]*q[None]*b;v=cv2.remap(L,X.astype(np.float32),Y.astype(np.float32),cv2.INTER_LINEAR);g=-np.gradient(v,axis=1);g=np.clip(g/8.,-.5,1.6);front=np.clip((np.cos(th)-.25)/.4,0,1)*np.clip((.85-np.abs(np.sin(th)))/.2,0,1);C=-g*(1-front[:,None])+.9*((q-.97)**2)[None]*(1+14*front[:,None])*4
    c3=cv2.remap(img.astype(np.float32),X.astype(np.float32),Y.astype(np.float32),cv2.INTER_LINEAR);hairy=(v<98)|(c3[...,0]-c3[...,2]<48);dq=3;ho=np.stack([np.roll(hairy,-k_,1) for k_ in range(1,dq+2)],-1).mean(-1);ho[:,-dq-1:]=hairy[:,-dq-1:];si=np.stack([np.roll(~hairy,k_,1) for k_ in range(1,dq+2)],-1).mean(-1);si[:,:dq+1]=1.;C=C-2.6*((ho>.7)&(si>.7))*(1-front[:,None])   # 살→머리카락으로 바뀌는 줄이 진짜 바깥선
    C2=np.concatenate([C,C,C]);D=C2[0].copy();P=[];J=np.arange(NR);pen=.10*np.abs(J[:,None]-J[None])+np.where(np.abs(J[:,None]-J[None])>3,9.,0)
    for i in range(1,len(C2)): T=D[None]+pen;k=T.argmin(1);P.append(k);D=T.min(1)+C2[i]
    j=int(D.argmin());pa=[j]
    for k in P[::-1]: j=int(k[j]);pa.append(j)
    qq=gaussian_filter1d(q[np.array(pa[::-1])[NA:2*NA]],3.,mode='wrap');
    if os.environ.get('EARDBG'): z=cv2.cvtColor(img[int(top)-40:int(bot)+40,int(bk)-40:int(fr)+60],cv2.COLOR_RGB2BGR).copy();z=cv2.resize(z,None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC);p=np.stack([(cx+np.cos(th)*qq*a-int(bk)+40)*4,(cy+np.sin(th)*qq*b-int(top)+40)*4],1).round().astype(np.int32);cv2.polylines(z,[p],True,(0,255,0),1);cv2.imwrite(os.environ['EARDBG'],z)
    return cx,cy,a,b,th,qq
def own_ear(EAR,c_s,xo,LITE):   # 귀를 새로 세운다: 앞쪽은 볼에 붙고 뒤로 갈수록 벌어지는 한 장 + 도톰한 테 + 뒷면. 굴곡은 원화 음영에서
    cx,cy,a,b,th,qq=ear_outline(EAR);na=28 if LITE else 84;nf=7 if LITE else 26;ta=np.linspace(-np.pi,np.pi,na,endpoint=False);R=np.interp(ta,th,qq,period=2*np.pi);iD=lambda x:((x-130)*1.5-1325)*S+.05;iZ=lambda y_:(810-(y_-PAD)*1.5)*S+1.515
    L=img.astype(np.float32)@np.array([.3,.59,.11],np.float32);l1=cv2.GaussianBlur(L,(0,0),2.);l2=cv2.GaussianBlur(L,(0,0),b*.45);sg=np.r_[0,np.linspace(.0,1.,nf)[1:]];out=[]
    def base(y,z): return np.c_[np.ones(len(y)),y,z-1.62,y*y,(z-1.62)**2,y*(z-1.62)]@c_s
    def put(q,t):   # 그림 자리와 머리 겉면
        px=cx+np.cos(t)*a*q;py=cy+np.sin(t)*b*q;y=-iD(px);z=iZ(py);return px,py,y,z,base(y,z)
    bx,by,byy,bz,bh=put(np.interp(np.array([np.pi-.35]),ta,R,period=2*np.pi),np.array([np.pi-.35]));Lm=float(np.clip(xo-bh[0],.009,.024));print('귀 벌어짐 %.0fmm (원화 끝 %.0f, 머리 겉면 %.0f)'%(Lm*1000,xo*1000,bh[0]*1000));fx=cx+a*.80
    def lean(px): t=np.clip((fx-px)/(fx-(cx-a)),0,1);return Lm*(t*t*(3-2*t)*.35+t*.65)
    V=[];UV=[];AO=[];T=np.tile(ta,nf-1)
    Q=np.repeat(sg[1:],na)*np.tile(R,nf-1);sq=np.repeat(sg[1:],na);px,py,y,z,h=put(np.r_[0.,Q],np.r_[0.,T]);sq=np.r_[0.,sq];ix=px.round().astype(int).clip(0,W_-1);iy=py.round().astype(int).clip(0,H_-1)
    rel=np.clip((l1[iy,ix]-l2[iy,ix])*.00009,-.0042,.0018)*np.clip((1-sq)/.12,0,1);le=lean(px);st=np.clip(le/(Lm*.35),0,1);e=np.clip((sq-.80)/.20,0,1);roll=(1-np.sqrt(np.maximum(1-e*e,0)))*.0034;rim=.0016*np.exp(-((sq-.86)/.09)**2);H=h+le+.0007+(rel+rim-roll)*st-(1-st)*.0016*np.clip((sq-.75)/.25,0,1)
    V=[np.stack([H,y,z],1)];UV=[np.stack([px,py],1)];AO=[1-np.clip(-rel/.0042,0,1)*.10];n1=1+(nf-1)*na
    F=[[0,1+k,1+(k+1)%na] for k in range(na)]
    for i in range(nf-2):
        for k in range(na): p,q_,r_,s_=1+i*na+k,1+i*na+(k+1)%na,1+(i+1)*na+k,1+(i+1)*na+(k+1)%na;F+=[[p,r_,s_],[p,s_,q_]]
    Hr=H[-na:];prev=n1-na
    for m,(q_,dk) in enumerate(((.985,.0022),(.93,.0042),(.80,.0060),(.60,.0095),(.42,.0200))):   # 뒷면: 테에서 안으로 말려 머리에 붙는다
        px,py,y,z,h=put(R*q_,ta);le=lean(px);back=np.maximum(h-.002,np.minimum(h+le-dk*1.15,Hr));V.append(np.stack([back,y,z],1));p2=put(R*.93,ta);UV.append(np.stack([p2[0],p2[1]],1));AO.append(np.full(na,(.94,.86,.78,.70,.62)[m]));cur=sum(len(x) for x in V)-na
        for k in range(na): p,q2,r_,s_=prev+k,prev+(k+1)%na,cur+k,cur+(k+1)%na;F+=[[p,r_,s_],[p,s_,q2]]
        prev=cur
    V=np.concatenate(V);UV=np.concatenate(UV);pad=34;uv=(UV-[EAR[4],EAR[0]]+10+pad).clip([11,11],[8+EAR[5]-EAR[4]+2*pad,8+EAR[1]-EAR[0]+2*pad])/[W_,H_];return V,np.array(F),uv,np.concatenate(AO)
EARC={};EARP=[]
def eye_patch(E,LITE):   # 눈알: 잘라 낸 눈 선 바로 안쪽에서 시작해 가운데가 볼록하고, 눈동자 자리는 정면을 보는 둥근 공이다
    c,tt,R,Cy,bu,ix,iz,Rb=E;nt=7 if LITE else 22;na=len(tt);gap=.0016;A=Cy.mean()+gap-bu;rr=np.linspace(0,EYE_RIM[0],nt)
    def Y(x,z):
        t=np.arctan2(z-c[1],x-c[0]);rt=np.interp(t,tt,R,period=2*np.pi);ct=np.interp(t,tt,Cy,period=2*np.pi);q=np.hypot(x-c[0],z-c[1])/rt;p=(ct+gap)*q*q+A*(1-q*q);t0=np.arctan2(iz-c[1],ix-c[0]);q0=np.hypot(ix-c[0],iz-c[1])/np.interp(t0,tt,R,period=2*np.pi);ap=(np.interp(t0,tt,Cy,period=2*np.pi)+gap)*q0*q0+A*(1-q0*q0)-.0008;d2=(x-ix)**2+(z-iz)**2;w=ap+Rb-np.sqrt(np.maximum(Rb*Rb-d2,(Rb*.15)**2));k=.0014;h=np.clip(.5+.5*(p-w)/k,0,1);e=np.clip((1-q)/.12,0,1);m=p*(1-h)+w*h-k*h*(1-h);return p*(1-e)+m*e
    G=np.array([[c[0],c[1]]]+[[c[0]+r*R[a]*np.cos(tt[a])*1.0,c[1]+r*R[a]*np.sin(tt[a])] for r in rr[1:] for a in range(na)]);e=2e-4;y=Y(G[:,0],G[:,1]);N=np.stack([(Y(G[:,0]+e,G[:,1])-Y(G[:,0]-e,G[:,1]))/(2*e),-np.ones(len(G)),(Y(G[:,0],G[:,1]+e)-Y(G[:,0],G[:,1]-e))/(2*e)],1);N/=np.linalg.norm(N,axis=1)[:,None];F=[[0,1+b,1+(b+1)%na] for b in range(na)]
    for i in range(nt-2):
        for b in range(na): p,q,r_,s_=1+i*na+b,1+i*na+(b+1)%na,1+(i+1)*na+b,1+(i+1)*na+(b+1)%na;F+=[[p,r_,s_],[p,s_,q]]
    return np.stack([G[:,0],y,G[:,1]],1),np.array(F),N
def lid_strip(E):   # 눈꺼풀 두께: 자른 피부 선에서 눈알 가장자리까지 이어 막는 테
    c,tt,R,Cy,bu,ix,iz,Rb=E;na=len(tt);V=[];N=[]
    for k,(m,d) in enumerate(((1.10,-.0002),(1.0,-.0004),(.985,.0006),(.965,.0019))):
        for a in range(na): V.append([c[0]+R[a]*m*np.cos(tt[a]),Cy[a]+d,c[1]+R[a]*m*np.sin(tt[a])]);q=np.array([-np.cos(tt[a])*(.0 if k<2 else .55),-1.,-np.sin(tt[a])*(.0 if k<2 else .55)]);N.append(q/np.linalg.norm(q))
    F=[]
    for i in range(3):
        for b in range(na): p,q,r_,s_=i*na+b,i*na+(b+1)%na,(i+1)*na+b,(i+1)*na+(b+1)%na;F+=[[p,r_,s_],[p,s_,q]]
    return np.array(V),np.array(F),np.array(N)
EYEH={}
EYEP={}
def build(add,grid,vnorm,nz,B,cloth,KX,RC,OUT,LITE,simp):
    HW={'head':1.}
    PAL_['hair_dark']=(RC.get('palette') or {}).get('hair_dark',[62,40,32])
    V,F,W=B['body'];hm=np.array([w.get('head',0)+w.get('neck_01',0) for w in W])
    keep=(V[:,2]>1.475)&(np.abs(V[:,0])<.13);Fh=F[keep[F].all(1)];u=np.unique(Fh);mp=-np.ones(len(V),int);mp[u]=np.arange(len(u));V0=V[u];Fh=mp[Fh];Wh=[W[i] for i in u]
    if LITE:V0,Fh,Wh=simp(V0,Fh,Wh,1300)
    if os.environ.get('EARDUMP'): np.savez(os.environ['EARDUMP'],V0=V0,F=Fh,V1=warp(V0))
    if not LITE and HPEAR(RC):   # 확대용: 귀 둘레 면을 잘게 나누고 둥글린다(Loop 방식) → 가까이 봐도 각지지 않는다
        for lv in range(2):
            _,iw=np.unique(V0.round(5),axis=0,return_inverse=True);iw=iw.ravel();nw_=iw.max()+1;PW=np.zeros((nw_,3));PW[iw]=V0;g=iw[Fh];c_9=V0[Fh].mean(1);sel=(np.abs(c_9[:,0])>(.060 if lv==0 else .067))&(c_9[:,2]>(1.582 if lv==0 else 1.590))&(c_9[:,2]<(1.672 if lv==0 else 1.664))&(c_9[:,1]>(-.080 if lv==0 else -.072))&(c_9[:,1]<(.015 if lv==0 else .0))
            sel|=((c_9[:,2]<(1.530 if lv==0 else 1.526))|((np.abs(c_9[:,0])<(.040 if lv==0 else .034))&(c_9[:,2]<(1.568 if lv==0 else 1.556))))&(c_9[:,1]<(.03 if lv==0 else .02))   # 턱 밑·목 앞도 잘게
            ed={};op={}
            for t in np.where(sel)[0]:
                for k in range(3): a,b,c=g[t][k],g[t][(k+1)%3],g[t][(k+2)%3];op.setdefault((min(a,b),max(a,b)),[]).append(c)
            inner={e for e,o in op.items() if len(o)==2};cnt={}
            for e in op: cnt.setdefault(e[0],[]).append(e);cnt.setdefault(e[1],[]).append(e)
            PN=PW.copy()
            for v,es in cnt.items():
                if all(e in inner for e in es): nb=[e[0] if e[1]==v else e[1] for e in es];n=len(nb);be=.1875 if n==3 else 3/(8*n);PN[v]=PW[v]*(1-n*be)+PW[nb].sum(0)*be
            V2=list(PN[iw]);W2=list(Wh);F2=[list(f) for f in Fh[~sel]];mid={}
            def md(i,j):
                k=(min(i,j),max(i,j))
                if k not in mid:
                    a,b=iw[i],iw[j];e=(min(a,b),max(a,b));p=(PW[a]+PW[b])/2 if e not in inner else (PW[a]+PW[b])*.375+(PW[op[e][0]]+PW[op[e][1]])*.125
                    w={};[w.__setitem__(x,w.get(x,0)+y*.5) for d in(Wh[i],Wh[j]) for x,y in d.items()];mid[k]=len(V2);V2.append(p);W2.append(w)
                return mid[k]
            for f in Fh[sel]: a,b,c=f;x,y,z=md(a,b),md(b,c),md(c,a);F2+=[[a,x,z],[x,b,y],[z,y,c],[x,y,z]]
            # 나눈 면과 안 나눈 면이 만나는 줄: 틈이 안 생기게 옆 면도 같이 쪼갠다
            wm={}
            for (i,j),m in mid.items(): wm[(min(iw[i],iw[j]),max(iw[i],iw[j]))]=m
            nf=(~sel).sum();F3=[]
            for f in F2[:nf]:
                hit=[k for k in range(3) if (min(iw[f[k]],iw[f[(k+1)%3]]),max(iw[f[k]],iw[f[(k+1)%3]])) in wm]
                if not hit: F3.append(f);continue
                poly=[]
                for k in range(3):
                    poly.append(f[k])
                    if k in hit: m=wm[(min(iw[f[k]],iw[f[(k+1)%3]]),max(iw[f[k]],iw[f[(k+1)%3]]))];poly.append(m)
                st=next(i for i,x in enumerate(poly) if x not in f);poly=poly[st:]+poly[:st];F3+=[[poly[0],poly[i],poly[i+1]] for i in range(1,len(poly)-1)]
            V0=np.array(V2);Wh=W2;Fh=np.array(F3+F2[nf:])
    V1=warp(V0);EAR=find_ear() if RC['art'].get('face_sheet') else None
    if EAR:
        t9,b9,o9,c9,k9_,f9=EAR;zt,zb=1.515+(810-(t9-PAD)*1.5)*S,1.515+(810-(b9-PAD)*1.5)*S;D9=lambda x:.05+((x-130)*1.5-1325)*S;yb9,yf9=-D9(k9_),-D9(f9);xo=o9*1.5*S
        em=(np.abs(V0[:,0])>.0745)&(V0[:,2]>1.583)&(V0[:,2]<1.657)&(-V0[:,1]<.068)&(-V0[:,1]>.020);q=V1[em];lo_,hi_=q.min(0),q.max(0);ax_=np.abs(q[:,0]);x0_,x1_=np.percentile(ax_,4),ax_.max();fz=(zt-zb)/(hi_[2]-lo_[2]);fy=(yb9-yf9)/(hi_[1]-lo_[1]);fx=np.clip((xo-x0_)/(x1_-x0_),.5,2.);print('귀 맞춤: 높이 %.0f%% 앞뒤 %.0f%% 튀어나옴 %.0f%% 위아래 %+.0fmm 앞뒤 %+.0fmm'%(fz*100,fy*100,fx*100,((zt+zb)-(hi_[2]+lo_[2]))*500,((yb9+yf9)-(hi_[1]+lo_[1]))*500))
        if .5<fz<2 and .5<fy<2:
            tg=V1.copy();tg[:,2]=zb+(V1[:,2]-lo_[2])*fz;tg[:,1]=yf9+(V1[:,1]-lo_[1])*fy;tg[:,0]=np.sign(V1[:,0])*(x0_+(np.abs(V1[:,0])-x0_)*fx);dl_=tg-V1
            s5=lambda v,a,b:(lambda q:q*q*(3-2*q))(np.clip((v-a)/(b-a),0,1));soft=s5(np.abs(V0[:,0]),.066,.079)*s5(V0[:,2],1.572,1.588)*(1-s5(V0[:,2],1.655,1.674))*(1-s5(-V0[:,1],.066,.084))*s5(-V0[:,1],.004,.020);V1=V1+dl_*soft[:,None]
            for sg9 in ():
                me=em&(V0[:,0]*sg9>0);dd,ii9=cKDTree(V0[me]).query(V0,k=6);w9=np.exp(-(dd/.012)**2)+1e-12;nb=(dl_[me][ii9]*w9[...,None]).sum(1)/w9.sum(1)[:,None];f9_=np.where(me,1.,np.clip(1-dd[:,0]/.020,0,1)**2*(V0[:,0]*sg9>0))[:,None];V1=np.where((V0[:,0]*sg9>0)[:,None],V1+np.where(me[:,None],dl_,nb)*f9_,V1)

    EAOK=None;ERV=None;CAN8=None;ES=np.zeros(len(V0))
    if EAR and HPEAR(RC):   # 귀: 기본 귀를 찌그러뜨리지 않고 통째로(한 배율로) 원화 귀 높이·자리에 옮긴다. 머리와 닿는 둘레만 부드럽게 잇는다
        V1=warp(V0);yy0,zz0,xx0=V0[:,1],V0[:,2],np.abs(V0[:,0]);bb0=(yy0>-.095)&(yy0<.045)&(zz0>1.560)&(zz0<1.690);rg0=(yy0>-.125)&(yy0<.075)&(zz0>1.535)&(zz0<1.715)&~bb0&(xx0>.045);Q0=lambda y,z:np.c_[np.ones(len(y)),y,z-1.62,y*y,(z-1.62)**2,y*(z-1.62)]
        c00=np.linalg.lstsq(Q0(yy0[rg0],zz0[rg0]),xx0[rg0],rcond=None)[0];of0=xx0-Q0(yy0,zz0)@c00;OE=bb0&(of0>.0025)&(xx0>.055);mo8=np.median(V0[OE][:,1:],axis=0);OE&=(np.abs(yy0-mo8[0])<.034)&(np.abs(zz0-mo8[1])<.050);e0=V0[OE];zl,zh=np.percentile(e0[:,2],[1,99]);yl,yh=np.percentile(e0[:,1],[1,99]);sc8=float(np.clip((zt-zb)/(zh-zl),.9,RC.get('face_shape',{}).get('ear_max',1.45)));print('귀 배율 원함 %.2f'%((zt-zb)/(zh-zl)));zc0,zc1=(zl+zh)/2,(zt+zb)/2;wy=V1[OE][:,1].mean();yc1=float(np.clip(yf9+(yh-yl)*sc8/2,wy-.010,wy+.010));print('귀 앞뒤 자리 %+.1fmm'%((yc1-wy)*1000));yc0=(yl+yh)/2
        for sg9 in (1,-1):
            sd_=V0[:,0]*sg9>0;rg1=rg0&sd_;c11=np.linalg.lstsq(Q0(V1[rg1][:,1],V1[rg1][:,2]),np.abs(V1[rg1][:,0]),rcond=None)[0];d8=cKDTree(V0[OE&sd_]).query(V0)[0];m8=np.clip(1-d8/np.where(-V0[:,1]>-e0[:,1].min()*.0+.045,.050,.032),0,1);m8=(m8*m8*(3-2*m8))*sd_;ny=yc1+(yy0-yc0)*sc8;nz8=zc1+(zz0-zc0)*sc8;bs8=Q0(ny,nz8)@c11;q8=OE&sd_;k8=int(np.argmax((bs8+of0*sc8)*q8));g8o=float(np.clip((xo-bs8[k8])/(of0[k8]*sc8),.8,1.5))*RC.get('face_shape',{}).get('ear_out',1.);print('귀 벌어짐 배율 %.2f (원화 끝 %.0fmm)'%(g8o,xo*1000));nx=bs8+of0*sc8*g8o
            if OWNEAR(RC):
                EARC[sg9]=(c11,xo);m8=np.clip(1-(d8-.004)/.016,0,1);m8=m8*m8*(3-2*m8)*sd_;V1[:,0]=V1[:,0]*(1-m8)+sg9*(Q0(V1[:,1],V1[:,2])@c11)*m8;continue
            V1=V1*(1-m8)[:,None]+np.stack([sg9*nx,ny,nz8],1)*m8[:,None];ES=np.maximum(ES,np.clip(1-d8/.006,0,1)*sd_)
        ERV=OE.copy();CAN8=bb0&(of0<-.0015)&(cKDTree(V0[OE]).query(V0)[0]<.016)   # 귓구멍 안쪽도 귀 그림으로
        # 오목한 곳은 살짝 어둡게
        _,iw=np.unique(V0.round(5),axis=0,return_inverse=True);iw=iw.ravel();P8=np.zeros((iw.max()+1,3));P8[iw]=V1;g8=iw[Fh];n8=vnorm(V1,Fh);nw=np.zeros_like(P8);np.add.at(nw,iw,n8);nw/=np.linalg.norm(nw,axis=1)[:,None]+1e-9;nw*=np.sign((nw*(P8-[0,-.05,1.65])).sum(1))[:,None];sm8=np.zeros_like(P8);ct=np.zeros(len(P8))
        for a_,b_ in ((0,1),(1,2),(2,0)): np.add.at(sm8,g8[:,a_],P8[g8[:,b_]]);np.add.at(sm8,g8[:,b_],P8[g8[:,a_]]);np.add.at(ct,g8[:,a_],1);np.add.at(ct,g8[:,b_],1)
        cv=((sm8/ct[:,None]-P8)*nw).sum(1)
        for _ in range(2):
            t8=np.zeros(len(P8))
            for a_,b_ in ((0,1),(1,2),(2,0)): np.add.at(t8,g8[:,a_],cv[g8[:,b_]]);np.add.at(t8,g8[:,b_],cv[g8[:,a_]])
            cv=.5*cv+.5*t8/ct
        EAOK=1-.16*np.clip(cv[iw]/.0012,0,1)*ES;print('기본 귀 그대로 옮김: 배율 %.2f, 점 %d개'%(sc8,int(OE.sum())))
    if RC['art'].get('face_sheet') and RC.get('eye_open',True):   # 눈꺼풀 구멍을 원화 눈의 크기·자리로: 그림 눈과 입체 눈이 어긋나 둘로 보이는 것을 없앤다
        e0_,ef0,_=B['eyes'];ai=img.astype(np.float32);sp7=ai.max(2)-ai.min(2);lu7=ai@np.array([.3,.59,.11],np.float32);Xof=lambda px:(px-FX(0.))/(FX(.1)-FX(0.))*.1;Zof=lambda py:(py-RY(1.6))/(RY(1.7)-RY(1.6))*.1+1.6;fb7=sorted([b for b in EYE_BOX if b[0]<620],key=lambda b:b[0])
        for s_ in (1,-1):
            m_=e0_[:,0]*s_>0;ce=np.array([s_*EYE_X*S,-(DX(EYE_SX)-.0195),Z(434)]);P0=(e0_[m_]-e0_[m_].mean(0))*1.42+ce;P0,Fe,_n,cb_,Re=ball(P0,False)
            b7=min(fb7,key=lambda b:abs(Xof(b[0])-ce[0]));cx,cy,rx,ry=b7;g7=np.zeros((H_,W_),np.uint8);cv2.ellipse(g7,(int(cx),int(cy)+PAD),(int(rx*1.15),int(ry*1.15)),0,0,360,1,-1);wy,wx=np.where((g7>0)&(sp7<75)&(lu7>95))
            if len(wx)<40: continue
            n6,l6,st6,_=cv2.connectedComponentsWithStats(((g7>0)&(sp7<75)&(lu7>95)).astype(np.uint8));kp6=np.isin(l6,[k for k in range(1,n6) if st6[k,4]>18]);wy6,wx6=np.where(kp6)
            if len(wx6)>40: wy,wx=wy6,wx6
            hu=cv2.convexHull(np.stack([wx,wy],1).astype(np.int32))[:,0].astype(float);hc6=(hu.max(0)+hu.min(0))/2;t6=np.linspace(-np.pi,np.pi,360,endpoint=False);im6=np.zeros((H_,W_),np.uint8);cv2.fillConvexPoly(im6,hu.astype(np.int32),1);rad6=[]
            for t_ in t6:
                q6=np.arange(0,rx*1.5,.25);u6=(hc6[0]+q6*np.cos(t_)).astype(int).clip(0,W_-1);v6=(hc6[1]-q6*np.sin(t_)).astype(int).clip(0,H_-1);o6=np.where(im6[v6,u6]>0)[0];rad6.append(q6[o6[-1]]+.5 if len(o6) else 1.)
            rad6=gaussian_filter1d(np.array(rad6),5.,mode='wrap')*RC.get('face_shape',{}).get('eye_size',.95);pxm=abs(Xof(1.)-Xof(0.));pzm=abs(Zof(1.)-Zof(0.));ol6=np.stack([Xof(hc6[0]+rad6*np.cos(t6)),Zof(hc6[1]-rad6*np.sin(t6))],1);EYEH[s_]=np.stack([hc6[0]+rad6*np.cos(t6),hc6[1]-rad6*np.sin(t6)],1)
            xa,xb=sorted([Xof(np.percentile(wx,1)),Xof(np.percentile(wx,99))]);zb_,za_=Zof(np.percentile(wy,98)),Zof(np.percentile(wy,3))
            def opening():
                N8=300;q_=2500.;T=[];im8=np.zeros((N8,N8),np.uint8);nf=V1[Fh];se=(np.abs(nf[:,:,0].mean(1)-ce[0])<.05)&(np.abs(nf[:,:,2].mean(1)-ce[2])<.05)&(nf[:,:,1].mean(1)<-.03);T=[(t[:,1].mean(),t,1) for t in nf[se]]+[(t[:,1].mean(),t,255) for t in P0[Fe]]
                for _,t,c_ in sorted(T,key=lambda t:-t[0]): cv2.fillConvexPoly(im8,np.stack([(t[:,0]-ce[0])*q_+150,150-(t[:,2]-ce[2])*q_],1).round().astype(np.int32),int(c_))
                n_,l_,st_,_=cv2.connectedComponentsWithStats((im8==255).astype(np.uint8))
                if n_<2: return None
                k=1+st_[1:,4].argmax();yy_,xx_=np.where(l_==k);return ce[0]+(np.percentile(xx_,1)-150)/q_,ce[0]+(np.percentile(xx_,99)-150)/q_,ce[2]+(150-np.percentile(yy_,98))/q_,ce[2]+(150-np.percentile(yy_,2))/q_
            o0=opening()
            for it in range(3):
                o_=opening()
                if o_ is None: break
                x0,x1,z0,z1=o_;cm=np.array([(x0+x1)/2,(z0+z1)/2]);ca=np.array([(xa+xb)/2,(za_+zb_)/2]);kx=np.clip((xb-xa)*.86/(x1-x0),.6,1.6);kz=np.clip((za_-zb_)*.74/(z1-z0),.5,1.6);d=V1[:,[0,2]]-cm;rr=np.hypot(d[:,0]/((x1-x0)/2),d[:,1]/((z1-z0)/2));wq=np.clip((2.3-rr)/1.05,0,1);wq=wq*wq*(3-2*wq)*(V1[:,1]<-.03)*(np.abs(V1[:,0]-ce[0])<.045);nx=ca[0]+d[:,0]*kx;nz7=ca[1]+d[:,1]*kz;dx=(nx-V1[:,0])*wq;dz=(nz7-V1[:,2])*wq;sph=lambda x,z:np.sqrt(np.maximum(Re*Re-(x-cb_[0])**2-(z-cb_[2])**2,(Re*.35)**2));dy=-(sph(V1[:,0]+dx,V1[:,2]+dz)-sph(V1[:,0],V1[:,2]))*np.clip((1.7-rr)/.6,0,1);V1=V1+np.stack([dx,dy*wq,dz],1)
            o1=opening()
            # 눈 선대로 피부를 자른다
            cc=np.array([(ol6[:,0].min()+ol6[:,0].max())/2,(ol6[:,1].min()+ol6[:,1].max())/2]);to=np.arctan2(ol6[:,1]-cc[1],ol6[:,0]-cc[0]);ro=np.hypot(*(ol6-cc).T);od=np.argsort(to);to,ro=to[od],ro[od];Rt=lambda t:np.interp(t,to,ro,period=2*np.pi)
            dx_,dz_=V1[:,0]-cc[0],V1[:,2]-cc[1];nr=(np.abs(dx_)<.045)&(np.abs(dz_)<.035)&(V1[:,1]<-.02)&(V1[:,0]*s_>-.004);fv=np.where(nr,np.hypot(dx_,dz_)/Rt(np.arctan2(dz_,dx_))-1,9.);new=[];mem={};A0=[];A1=[];AW=[];src9=[];base=len(V1);Wh=list(Wh)
            def cut9(i,j):
                a,b=(i,j) if (tuple(V0[i].round(5)),i)<(tuple(V0[j].round(5)),j) else (j,i);k=(a,b)
                if k not in mem:
                    lo,hi=0.,1.;fa=fv[a]
                    for _ in range(14):   # 곡선과 만나는 자리를 이분법으로 정확히
                        m=(lo+hi)/2;p=V1[a]*(1-m)+V1[b]*m;f=np.hypot(p[0]-cc[0],p[2]-cc[1])/Rt(np.arctan2(p[2]-cc[1],p[0]-cc[0]))-1
                        if (f>0)==(fa>0): lo=m
                        else: hi=m
                    m=(lo+hi)/2;mem[k]=base+len(mem);A0.append(V0[a]*(1-m)+V0[b]*m);A1.append(V1[a]*(1-m)+V1[b]*m);AW.append(Wh[a] if m<.5 else Wh[b]);src9.append(a if m<.5 else b)
                return mem[k]
            for t3 in Fh:
                m3=fv[t3]<0;n3=m3.sum()
                if n3==0: new.append(t3);continue
                if n3==3: continue
                k=int(np.where(m3==(n3==1))[0][0]);a,b,c_=t3[k],t3[(k+1)%3],t3[(k+2)%3];p1,p2=cut9(a,b),cut9(a,c_)
                if n3==1: new+=[[p1,b,c_],[p1,c_,p2]]
                else: new.append([a,p1,p2])
            if mem:
                A1=np.array(A1);A0=np.array(A0);ta=np.arctan2(A1[:,2]-cc[1],A1[:,0]-cc[0]);na=20 if LITE else 72;tt=np.linspace(-np.pi,np.pi,na,endpoint=False);dt=np.abs((ta[None]-tt[:,None]+np.pi)%(2*np.pi)-np.pi);Cy=np.array([A1[dt[q]<.20][:,1].min() if (dt[q]<.20).any() else np.nan for q in range(na)]);g9=~np.isnan(Cy);Cy=np.interp(tt,tt[g9],Cy[g9],period=2*np.pi);Cy=gaussian_filter1d(Cy,na/36,mode='wrap')
                cy9=np.interp(ta,tt,Cy,period=2*np.pi);fr9=A1[:,1]<cy9+.0045;A1[fr9,1]=cy9[fr9];src9=np.array(src9);V0=np.concatenate([V0,A0]);V1=np.concatenate([V1,A1]);Wh=Wh+AW;Fh=np.array(new);ES=np.concatenate([ES,np.zeros(len(A0))])
                # 선 둘레 피부도 부드럽게 따라온다
                dx_,dz_=V1[:,0]-cc[0],V1[:,2]-cc[1];rq=np.hypot(dx_,dz_)/Rt(np.arctan2(dz_,dx_));cy8=np.interp(np.arctan2(dz_,dx_),tt,Cy,period=2*np.pi);ba=(rq>1.001)&(rq<1.22)&(np.abs(V1[:,1]-cy8)<.005)&(np.abs(dx_)<.045);V1[ba,1]=V1[ba,1]*(1-(1-(rq[ba]-1)/.22)*.5)+cy8[ba]*(1-(rq[ba]-1)/.22)*.5
                if EAOK is not None: EAOK=np.concatenate([EAOK,np.ones(len(A0))]);ERV=np.concatenate([ERV,np.zeros(len(A0),bool)]);CAN8=np.concatenate([CAN8,np.zeros(len(A0),bool)])
                EYEP[s_]=(cc,tt,Rt(tt),Cy,.0040,ce[0],ce[2],float(np.clip(Re,.011,.016)));print('눈 선 자름: 점 %d, 앞뒤 %.1fmm'%(len(A0),np.ptp(Cy)*1000))
            print('눈 구멍 %s: %s → %s, 원화 %.1fx%.1fmm'%('왼' if s_>0 else '오른','%.1fx%.1f'%((o0[1]-o0[0])*1000,(o0[3]-o0[2])*1000) if o0 else '?','%.1fx%.1f'%((o1[1]-o1[0])*1000,(o1[3]-o1[2])*1000) if o1 else '?',(xb-xa)*1000,(za_-zb_)*1000))
    if EAR and OWNEAR(RC): EAOK=None;ERV=None;CAN8=None;ES=np.zeros(len(V0))
    # 이음매가 벌어지지 않게 같은 자리끼리 법선 평균
    k=np.round(V0,5);_,inv=np.unique(k,axis=0,return_inverse=True);inv=inv.ravel();n=vnorm(V1,Fh);a=np.zeros((inv.max()+1,3));np.add.at(a,inv,n);N=nz(a[inv])
    if (N*(V1-[0,-.05,1.65])).sum()<0:Fh=Fh[:,::-1];N=-N
    uf=np.stack([FX(V1[:,0])/W_,RY(V1[:,2])/H_],1);us=np.stack([SX(-V1[:,1])/W_,RY(V1[:,2])/H_],1)
    us0=us.copy();ear=(np.abs(V0[:,0])>.0685)&(V0[:,2]>1.59)&(V0[:,2]<1.66)&(-V0[:,1]<.075);us[:,1]=np.where(ear,np.maximum(us[:,1],(428/1.5+PAD)/H_),us[:,1]);us[:,0]=np.where(ear,np.clip(us[:,0],(130+(1282+EAR_DX)/1.5)/W_,(130+(1385+EAR_DX)/1.5)/W_),us[:,0])
    if EAR:   # 귀에 머리카락 색이 묻지 않게: 살색이 아닌 자리를 짚은 점은 가장 가까운 귀 살색으로 옮긴다
        us=us0;h8=cv2.cvtColor(img,cv2.COLOR_RGB2HSV);sk8=fg&(lum>118)&(h8[...,0]<25)&~hair;sk8[:,:620]=False;sk8[:,1420:]=False;sk8=cv2.erode(cv2.morphologyEx(sk8.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5))),np.ones((7,7)))>0
        from scipy.ndimage import distance_transform_edt as ed8
        cxe,cye=(EAR[4]+EAR[5])/2,(EAR[0]+EAR[1])/2;rxe,rye=max(EAR[5]-EAR[4],(EAR[1]-EAR[0])*.62)/2,(EAR[1]-EAR[0])/2;pu,pv=us[:,0]*W_-cxe,us[:,1]*H_-cye;on8=(ES>.22)|(CAN8 if CAN8 is not None else False)
    w=np.clip((np.abs(N[:,0])-.50)/.30,0,1); D=-V1[:,1]; w=np.maximum(w,np.clip((.115-D)/.03,0,1)); w=np.where((np.abs(V0[:,0])>.066)&(V0[:,2]>1.59)&(V0[:,2]<1.65)&(-V0[:,1]<.075),1,w); w=w*(1-.85*(lambda q:q*q*(3-2*q))(np.clip((D-.128)/.050,0,1)))   # 정면 그림과 옆 그림이 바뀌는 자리를 넓게 섞는다(볼에 세로줄이 안 생기게)
    for E9 in EYEP.values():   # 눈 둘레는 정면 그림 한 장만 쓴다: 옆 그림의 눈 선이 어긋나 두 줄로 겹치지 않게
        dx9,dz9=V1[:,0]-E9[0][0],V1[:,2]-E9[0][1];de9=np.hypot(dx9,dz9)-np.interp(np.arctan2(dz9,dx9),E9[1],E9[2],period=2*np.pi);f9=np.clip((.019-de9)/.009,0,1)*(V1[:,1]<-.03);w=w*(1-f9*f9*(3-2*f9))
    if RC['art'].get('face_sheet') and not LITE and (RC['parts'].get('hair') or {}).get('nape',True):   # 가벼운 모델은 그림 한 장에 뒷그림이 없어 쓰지 않는다   # 목덜미 뒤쪽은 원화 뒷그림
        bz=(N[:,1]>.42)&(V1[:,1]>.0);uf[bz]=np.stack([BX(V1[bz,0]*.84)/W_,RY(V1[bz,2])/H_],1);w=np.where(bz,1-np.clip((N[:,1]-.56)/.24,0,1),w)
    if RC['art'].get('face_sheet'): w=w*np.where((V1[:,2]<1.535)&(-V1[:,1]>.0),np.clip((np.abs(V1[:,0])-.018)/.030,0,1),1.)   # 목 가운데는 정면 그림만(옆 그림 가장자리의 어두운 색이 묻지 않게)
    col=np.stack([1-w,np.ones(len(w)),np.ones(len(w))],1)
    # 턱선: 귀 밑에서 턱 끝으로 이어지는 선 아래를 안으로 깎는다
    je=np.array([-.030,1.580]);jc=V1[np.argmin(np.where((np.abs(V1[:,0])<.01)&(V1[:,2]<1.545)&(V1[:,2]>1.50),V1[:,1],9))][[1,2]];jd=(jc-je)/np.linalg.norm(jc-je);rel_=V1[:,[1,2]]-je;tj=rel_@jd/np.linalg.norm(jc-je);hj_=rel_[:,1]-rel_[:,0]*jd[1]/jd[0]
    jw=np.clip((tj+.02)/.15,0,1)*np.clip((.90-tj)/.25,0,1)*np.exp(-((hj_+.020)/.014)**2)*(hj_<0);js=RC.get('face_shape',{}).get('jawline',0. if RC.get('sex')=='f' else 1.);V1=V1+np.stack([-np.sign(V1[:,0])*np.minimum(np.abs(V1[:,0])*.16,.011)*jw*js,.007*jw*js,.004*jw*js],1)
    up_=np.clip((tj+.02)/.15,0,1)*np.clip((.95-tj)/.15,0,1)*np.exp(-((hj_-.006)/.008)**2);V1=V1+np.stack([np.sign(V1[:,0])*.0028*up_*js*(np.abs(V1[:,0])>.03),0*up_,0*up_],1);JAO=1-.0*js*np.clip((tj+.05)/.2,0,1)*np.clip((1.05-tj)/.1,0,1)*np.exp(-np.maximum(-hj_-.012,0)/.040)*np.clip((-hj_-.001)/.014,0,1)
    if RC['art'].get('face_sheet') and RC.get('face_shape',{}).get('under_chin',True):   # 턱 밑: 원화 옆 윤곽대로 턱 아래를 안으로 넣고 목을 세운다
        iD=lambda x:((x-130)*1.5-1325)*S+.05;iZ=lambda y_:(810-(y_-PAD)*1.5)*S+1.515;rows=np.arange(int(RY(1.560)),min(int(RY(1.440)),H_-2));xf=[]
        for r_ in rows: q=np.where(fg[r_,620:1420])[0];xf.append(q.max()+620 if len(q) else np.nan)
        xf=np.array(xf,float);ok9=~np.isnan(xf);rows,xf=rows[ok9],xf[ok9];k9=max(6,int(.006/(1.5*S)));dr=xf[:-k9]-xf[k9:]
        if len(dr)>10 and dr.max()*1.5*S>.012:
            i9=int(dr.argmax());rc=rows[i9]+k9*.5;zc9=iZ(rc);zr=iZ(rows);Dt=iD(xf);us9=zr<zc9-.0035;o9=np.argsort(zr[us9]);zt9,Dt9=zr[us9][o9],gaussian_filter1d(Dt[us9][o9],2.);D9=-V1[:,1];md=np.abs(V1[:,0])<.013
            zb9=np.arange(zc9-.085,zc9+.012,.003);Dm=np.array([D9[md&(np.abs(V1[:,2]-z_)<.0035)].max() if (md&(np.abs(V1[:,2]-z_)<.0035)).any() else np.nan for z_ in zb9]);g9_=~np.isnan(Dm)
            if g9_.sum()<3: print('턱 밑 맞추기 건너뜀: 턱 높이를 못 찾음 %.3f'%zc9);g9_[:]=True;Dm=np.interp(zb9,zt9,Dt9)
            Dm=np.interp(zb9,zb9[g9_],Dm[g9_]);z9=V1[:,2]
            sh=np.interp(z9,zb9,Dm)-np.interp(z9,zt9,Dt9);sh=np.clip(sh*RC.get('face_shape',{}).get('chin_in',1.10),-.006,.075)*(lambda q:q*q*(3-2*q))(np.clip((zc9+.003-z9)/.011,0,1))*np.clip((z9-(zc9-.12))/.030,0,1)
            Dk=np.interp(z9,zt9,Dt9)-.075;w9_=np.clip((D9-Dk)/np.maximum(np.interp(z9,zb9,Dm)-Dk,.02),0,1);w9_=w9_*w9_*(3-2*w9_);hd9=(ES<.02);mv=sh*w9_*hd9;V1=V1.copy();V1[:,1]+=mv
            # 아래턱뼈 선 밑은 목 기둥 쪽으로 넣는다
            lob=iZ(EAR[1]) if EAR else 1.585;yl9=-.020;Dc=iD(xf[max(i9-2,0)])-.012;zj=np.interp(-V1[:,1],[yl9,yl9+.15*(Dc-yl9),Dc],[lob,zc9+.40*(lob-zc9),zc9]);lv=(np.abs(z9-(zc9-.020))<.006)&hd9;ax9=np.percentile(np.abs(V1[lv,0]),97);f0=float(np.interp(zc9-.020,zt9,Dt9));b0=-np.percentile(V1[lv,1],98);cD=(f0+b0)/2;bD=(f0-b0)/2
            D9=-V1[:,1];rho=np.hypot(V1[:,0]/ax9,(D9-cD)/bD);t9_=np.clip((zj-.003-z9)/.012,0,1);t9_=t9_*t9_*(3-2*t9_)*np.clip((D9-cD+.025)/.03,0,1)*np.clip((z9-(zc9-.030))/.012,0,1)*hd9;f9_=1+(1/np.maximum(rho,1.)-1)*t9_*RC.get('face_shape',{}).get('chin_tuck',.12 if RC.get('sex')=='f' else .45);x_o=V1.copy();V1[:,0]*=f9_;V1[:,1]=-(cD+(D9-cD)*f9_)
            mvd=(np.abs(mv)>.0006)|(np.linalg.norm(V1-x_o,axis=1)>.0006);us[mvd,0]=SX(-V1[mvd,1])/W_;uf[mvd,0]=FX(V1[mvd,0])/W_;print('턱 밑 맞춤: 턱 끝 높이 %.3f, 앞뒤 최대 %.0fmm, 옆 최대 %.0fmm, 점 %d'%(zc9,mv.max()*1000,np.linalg.norm(V1-x_o,axis=1).max()*1000,mvd.sum()));print('  후보',int(((z9<zc9)&(z9>zc9-.07)).sum()),'머리뼈',int(((z9<zc9)&(z9>zc9-.07)&hd9).sum()),set(k for w in Wh for k in w),'전체',len(V1),'높이 최저 %.3f'%V1[:,2].min())
    if EAR and RC['art'].get('face_sheet') and RC.get('face_shape',{}).get('match_width',True):   # 얼굴 폭: 귀 밑에서 턱까지 정면 윤곽 너비를 원화와 같게(여자·마른 얼굴에서 턱이 지나치게 깎이지 않게)
        iZ2=lambda y_:(810-(y_-PAD)*1.5)*S+1.515;r0_=int(EAR[1])+4;rw2=np.arange(r0_,int(RY(1.517)));wd2=[]
        lf2=cv2.GaussianBlur(img.astype(np.float32),(0,0),1.)@np.array([.3,.59,.11],np.float32);beard2=float(RC['parts'].get('hair',{}).get('beard',0))>0 or (lf2[int(RY(1.535)),360:405].mean()<95);sk2=fg&((~hair)&(lf2>100) if not beard2 else True)
        for r_ in rw2:   # 가운데에서 양쪽으로 살이 이어지는 데까지만(옆으로 흘러내린 머리카락은 얼굴이 아니다)
            e2=[]
            for sg in (1,-1): q=sk2[r_,382+sg*np.arange(74,230)];g2=np.where(np.convolve(~q,np.ones(4),'valid')>=4)[0];e2.append(74+(g2[0] if len(g2) else 156))
            wd2.append(np.mean(e2)*1.5*S)
        if os.environ.get('FWDBG'): z_=cv2.cvtColor(img[250:700,200:570],cv2.COLOR_RGB2BGR).copy();[cv2.circle(z_,(int(382+sg*w_/(1.5*S))-200,int(r_)-250),1,(0,255,0),-1) for r_,w_ in zip(rw2,wd2) for sg in (1,-1)];z_[~fg[250:700,200:570]]//=2;cv2.imwrite(os.environ['FWDBG'],cv2.resize(z_,None,fx=2,fy=2))
        wd2=gaussian_filter1d(np.array(wd2),2.);dn=np.where(np.gradient(wd2)>-.00022)[0];k_=int(dn[dn>6][0]) if (dn>6).any() else len(wd2);zA=iZ2(rw2[:k_]);wA=wd2[:k_]
        if k_>6:
            zq=np.linspace(zA[-1],zA[0],12);mx=[]
            for z_ in zq: m_=(np.abs(V1[:,2]-z_)<.005)&(-V1[:,1]>.030)&(ES<.02);mx.append(np.percentile(np.abs(V1[m_,0]),99) if m_.sum()>6 else np.nan)
            mx=np.array(mx);ra=np.interp(zq,zA[::-1],wA[::-1])/mx;ra=gaussian_filter1d(np.where(np.isnan(ra),1.,np.clip(ra,.88,1.32)),1.2);zz=V1[:,2];g_=np.interp(zz,np.r_[zq[0]-.014,zq,zq[-1]+.095],np.r_[1.,ra,1.]);fr_=np.clip((-V1[:,1]+.010)/.035,0,1)*np.clip((np.abs(V1[:,0])-.006)/.02,0,1);V1=V1.copy();V1[:,0]*=1+(g_-1)*fr_;uf[:,0]=np.where(np.abs(g_-1)*fr_>.004,FX(V1[:,0])/W_,uf[:,0]);print('얼굴 폭 맞춤: 원화/모델',ra.round(2).tolist())
    if EAR and RC['art'].get('face_sheet') and RC.get('face_shape',{}).get('jaw_outline',True):   # 얼굴선: 원화 정면에서 귀 밑~턱 끝~귀 밑 선을 통째로 따서 모형 얼굴선을 맞춘다
        zc4=1.566;cx4,cy4=382.,RY(zc4);tt4=np.radians(np.arange(-14,195,3.));PX4=1.5*S;zch4=float(locals().get('zc9',1.515));lob4=1.515+(810-(EAR[1]-PAD)*1.5)*S;Dc4=-V1[(np.abs(V1[:,0])<.015)&(V1[:,2]>zch4)&(V1[:,2]<zch4+.03),1].min() if False else float(np.percentile(-V1[(np.abs(V1[:,0])<.02)&(V1[:,2]>zch4)&(V1[:,2]<zch4+.03),1],95));zj4=np.interp(-V1[:,1],[-.020,-.020+.15*(Dc4+.008),Dc4-.012],[lob4,zch4+.40*(lob4-zch4),zch4]);abv=np.clip((V1[:,2]-zj4+.006)/.010,0,1);fm=(-V1[:,1]>-.030)&(ES<.02)&(V1[:,2]>zj4-.003)&(V1[:,2]<zc4+.06);ang4=np.arctan2(-(V1[:,2]-zc4),V1[:,0]);r4=np.hypot(V1[:,0],V1[:,2]-zc4);wrap4=lambda a:(a+np.pi/2)%(2*np.pi)-np.pi/2;aw=wrap4(ang4)
        Rm=np.array([np.percentile(r4[fm&(np.abs(aw-t_)<.07)],97.5) if (fm&(np.abs(aw-t_)<.07)).sum()>4 else np.nan for t_ in tt4]);ok4=~np.isnan(Rm)
        FF_='sl/taw/%s/face_fit.json'%RC['id'];pre4=json.load(open(FF_)).get('jaw') if LITE and os.path.exists(FF_) else None
        if pre4: Rm=np.array(pre4[0]);ok4=np.ones(len(tt4),bool)
        if ok4.sum()>30:
            Rm=gaussian_filter1d(np.interp(tt4,tt4[ok4],Rm[ok4]),1.5)
            rr4=int(RY(lob4-.004));sg4=[]
            for sg in (1,-1):
                lr4=cv2.cvtColor(img[rr4-2:rr4+3],cv2.COLOR_RGB2LAB).astype(float).mean(0);x_=382+sg*np.arange(74,210);bad4=(~fg[rr4,x_])|(lr4[x_,0]<105);b4=np.where(bad4)[0];sg4.append(74+(b4[0] if len(b4) else 100))
            hw4=float(np.mean(sg4))*PX4;bb4=zc4-zch4;ex4=2.35;Rp=(np.abs(np.cos(tt4)/hw4)**ex4+np.where(np.sin(tt4)>0,np.abs(np.sin(tt4)/bb4)**ex4,0))**(-1/ex4);Rp=np.where(np.sin(tt4)<0,hw4/np.maximum(np.cos(tt4)*np.sign(np.cos(tt4)),.5),Rp);q4=np.linspace(.80,1.20,60);im4=cv2.cvtColor(cv2.GaussianBlur(img,(0,0),1.6),cv2.COLOR_RGB2LAB).astype(np.float32);X4=cx4+np.cos(tt4)[:,None]*q4[None]*Rp[:,None]/PX4;Y4=cy4+np.sin(tt4)[:,None]*q4[None]*Rp[:,None]/PX4;v4=cv2.remap(im4,X4.astype(np.float32),Y4.astype(np.float32),cv2.INTER_LINEAR);k4=3;dL=np.roll(v4[...,0],k4,1)-np.roll(v4[...,0],-k4,1);dC=np.abs(np.roll(v4[...,1:],k4,1)-np.roll(v4[...,1:],-k4,1)).sum(-1);g4=np.clip(dL,0,40)+.8*np.clip(dC,0,40);g4[:,:k4]=0;g4[:,-k4:]=0;ins=np.roll(v4[...,0],k4,1);hairy4=lf4_<95 if False else (ins<95);g4=np.where(hairy4&(float(RC['parts'].get('hair',{}).get('beard',0))==0)&(np.median(ins)>110),0,g4);C4=-np.minimum(g4/12.,1.6)+1.2*(q4[None]-1)**2*6;J4=np.arange(len(q4));pen4=.16*np.abs(J4[:,None]-J4[None])+np.where(np.abs(J4[:,None]-J4[None])>4,9.,0);D4=C4[0].copy();P4_=[]
            for i_ in range(1,len(tt4)): T4=D4[None]+pen4;kk=T4.argmin(1);P4_.append(kk);D4=T4.min(1)+C4[i_]
            j_=int(D4.argmin());pa=[j_]
            for kk in P4_[::-1]: j_=int(kk[j_]);pa.append(j_)
            qa=gaussian_filter1d(q4[np.array(pa[::-1])],2.2);qa=(qa+np.interp(np.pi-tt4,tt4,qa))/2;Ra4=qa*Rp;qa=np.clip(Ra4/Rm,.80,1.35)   # 좌우 평균
            if not LITE: FIT_['jaw']=[Rm.tolist(),qa.tolist()]
            elif pre4: qa=np.array(pre4[1])
            if os.environ.get('JAWDBG'): z_=cv2.cvtColor(img[250:720,200:570],cv2.COLOR_RGB2BGR).copy();z_=cv2.resize(z_,None,fx=2,fy=2);[cv2.polylines(z_,[np.stack([(cx4+np.cos(tt4)*Rm*f_/PX4-200)*2,(cy4+np.sin(tt4)*Rm*f_/PX4-250)*2],1).astype(np.int32)],False,c_,1) for f_,c_ in ((qa,(0,255,0)),(1.,(0,0,255)))];cv2.imwrite(os.environ['JAWDBG'],z_)
            fq4=np.interp(aw,np.r_[tt4[0]-.35,tt4,tt4[-1]+.35],np.r_[1.,qa,1.]);u4=r4/np.interp(aw,tt4,Rm);we=np.clip((u4-.50)/.42,0,1);we=we*we*(3-2*we)*np.clip((-V1[:,1]+.030)/.040,0,1)*abv*(ES<.02)*((aw>tt4[0]-.35)&(aw<tt4[-1]+.35));f4=1+(fq4-1)*we;V1=V1.copy();V1[:,0]*=f4;V1[:,2]=zc4+(V1[:,2]-zc4)*f4;m4=np.abs(f4-1)>.002;uf[m4]=np.stack([FX(V1[m4,0])/W_,RY(V1[m4,2])/H_],1);us[m4,1]=RY(V1[m4,2])/H_;print('얼굴선 맞춤: 원화/모델 %.2f~%.2f'%(qa.min(),qa.max()))
    if EAR and RC['art'].get('face_sheet') and RC.get('face_shape',{}).get('match_neck',True):   # 목 굵기: 원화 정면의 목 너비에 맞춘다(기본 목은 남자라 여자 얼굴에서 턱선이 묻힌다)
        iZ3=lambda y_:(810-(y_-PAD)*1.5)*S+1.515;rw3=np.arange(int(RY(1.508)),min(int(RY(1.478)),H_-2));wn=[]
        for r_ in rw3: q=np.where(fg[r_,382-200:382+200])[0];wn.append(np.ptp(q)/2*1.5*S if len(q) else np.nan)
        an3=float(np.nanpercentile(wn,15)) if len(wn) else np.nan;zz=V1[:,2];nk=(zz<1.507)&(zz>1.492)&(ES<.02)&(-V1[:,1]<.06);mn3=float(np.percentile(np.abs(V1[nk,0]),96)) if nk.sum()>10 else np.nan
        FF_='sl/taw/%s/face_fit.json'%RC['id']   # 확대용에서 잰 값을 가벼운 모델도 그대로 쓴다: 점이 적어 못 재거나 모양이 달라지지 않게
        if not LITE and np.isfinite(an3) and np.isfinite(mn3): FIT_['neck']=[an3,mn3];json.dump(FIT_,open(FF_,'w'))
        elif LITE and os.path.exists(FF_): an3,mn3=json.load(open(FF_)).get('neck',[an3,mn3])
        if np.isfinite(an3) and np.isfinite(mn3):
            an3*=RC.get('face_shape',{}).get('neck_wide',1.04 if RC.get('sex')=='f' else 1.);rt3=float(np.clip(an3/mn3,.62,1.08));zl3=iZ3(EAR[1]);wz=np.clip((zl3+.004-zz)/.030,0,1);wz=wz*wz*(3-2*wz);bk3=np.clip((.045+V1[:,1])/.035+1e-9,0,1) if False else np.clip((.050-(-V1[:,1]))/.040,0,1);low3=np.clip((1.512-zz)/.014,0,1);w3=wz*np.maximum(bk3,low3)*(ES<.02);V1=V1.copy();x3=np.abs(V1[:,0]);V1[:,0]*=1+(rt3-1)*w3*np.clip(x3/(mn3*.6),0,1);cl3=an3*1.02+np.maximum(zz-1.500,0)*3.;k3=(zz<1.512)&(np.abs(V1[:,0])>cl3)&(ES<.02);V1[k3,0]=np.sign(V1[k3,0])*cl3[k3];uf[:,0]=np.where((w3>.01)&(-V1[:,1]>0),FX(V1[:,0])/W_,uf[:,0]);print('목 굵기 맞춤: 원화 %.0fmm / 모델 %.0fmm → %.2f배'%(an3*1000,mn3*1000,rt3))
    cr5=RC.get('face_shape',{}).get('chin_round',.022 if RC.get('sex')=='f' else 0.)
    if cr5 and RC['art'].get('face_sheet'):   # 둥근 턱: 턱 앞면을 가로로 둥글게 만다(네모난 턱 모서리가 45도에서 튀어나오지 않게). 값 = 둥글기 반지름(m)
        D6=-V1[:,1];z6=V1[:,2];bz=np.arange(1.505,1.566,.004);md6=(np.abs(V1[:,0])<.010)&(D6>.05);fz=np.array([D6[md6&(np.abs(z6-b_)<.004)].max() if (md6&(np.abs(z6-b_)<.004)).any() else np.nan for b_ in bz]);g6=~np.isnan(fz)
        if g6.sum()>4:
            fz=np.interp(bz,bz[g6],fz[g6]);tgt6=np.interp(z6,bz,fz)-np.maximum(np.abs(V1[:,0])-.006,0)**2/(2*cr5);zw=np.clip((z6-1.508)/.006,0,1)*np.clip((1.562-z6)/.016,0,1);ex6=np.clip(D6-tgt6,0,.022)*zw*(D6>.02)*(ES<.02);V1=V1.copy();V1[:,1]+=ex6;print('둥근 턱: 최대 %.0fmm 들임'%(ex6.max()*1000))
    if RC['art'].get('face_sheet') and not LITE and RC.get('face_shape',{}).get('jaw_smooth',14 if RC.get('sex')=='f' else 6):   # 볼~턱~목 면 다듬기: 여러 손질이 겹친 잔굴곡을 편다(코·입·눈은 건드리지 않는다)
        nw5=inv.max()+1;P5=np.zeros((nw5,3));c5=np.bincount(inv,minlength=nw5)[:,None];np.add.at(P5,inv,V1);P5/=c5;P0_5=P5.copy();g5=inv[Fh];E5=np.unique(np.sort(np.vstack([g5[:,[0,1]],g5[:,[1,2]],g5[:,[2,0]]]),1),axis=0);E5=E5[E5[:,0]!=E5[:,1]];dg=np.bincount(E5.ravel(),minlength=nw5)[:,None].clip(1);z5=P5[:,2];x5=np.abs(P5[:,0]);D5=-P5[:,1];chin5=np.clip((x5-.022)/.022,0,1);w5=np.clip((z5-1.486)/.012,0,1)*np.clip((1.612-z5)/.030,0,1)*np.where(D5>.02,chin5,1.)*np.clip((.150-D5)/.03,0,1);w5=w5[:,None]
        for it5 in range(int(RC.get('face_shape',{}).get('jaw_smooth',14 if RC.get('sex')=='f' else 6))):
            for lam in (.60,-.34):   # 줄어들지 않게 폈다 되돌린다
                S5=np.zeros_like(P5);np.add.at(S5,E5[:,0],P5[E5[:,1]]);np.add.at(S5,E5[:,1],P5[E5[:,0]]);P5=P5+lam*w5*(S5/dg-P5)
        V1=V1+(P5-P0_5)[inv];print('볼~턱 다듬기: 최대 %.1fmm'%(np.linalg.norm(P5-P0_5,axis=1).max()*1000))
    n=vnorm(V1,Fh);a=np.zeros((inv.max()+1,3));np.add.at(a,inv,n);N3=nz(a[inv]);N3*=np.sign((N3*N).sum(1)+1e-9)[:,None];N=N3
    if RC['art'].get('face_sheet') and RC.get('face_shape',{}).get('lite_copy',True):   # 가벼운 모델 얼굴 = 확대용 얼굴을 그대로 옮긴 것: 적은 점으로 다시 계산하다 면이 접히거나 빛이 깨지지 않게
        FP_='sl/taw/%s/face_full.npz'%RC['id']
        if not LITE: np.savez(FP_,V0=V0.astype(np.float32),V1=V1.astype(np.float32),N=N.astype(np.float32),w=w.astype(np.float32))
        elif os.path.exists(FP_):
            z_=np.load(FP_);dq,iq=cKDTree(z_['V0']).query(V0,k=4);wq=1/(dq+2e-4)**2;wq/=wq.sum(1)[:,None];same=np.sign(z_['V0'][iq][:,:,0])*np.sign(V0[:,0])[:,None]>=0;wq=np.where(same|(np.abs(V0[:,0])<.004)[:,None],wq,1e-9);wq/=wq.sum(1)[:,None];near=np.clip(1-(dq[:,0]-.010)/.010,0,1)[:,None];T1=(z_['V1'][iq]*wq[...,None]).sum(1);TN=nz((z_['N'][iq]*wq[...,None]).sum(1));V1=V1*(1-near)+T1*near;N=nz(N*(1-near)+TN*near);uf=np.stack([FX(V1[:,0])/W_,RY(V1[:,2])/H_],1);us=np.stack([SX(-V1[:,1])/W_,RY(V1[:,2])/H_],1);w2=(z_['w'][iq]*wq).sum(1);col[:,0]=1-w2;print('가벼운 얼굴: 확대용 모양을 옮김 %d점'%int((near[:,0]>.5).sum()))
    if os.environ.get('PROFDBG'):
        o_9=[]
        for z_ in np.arange(1.500,1.70,.008):
            r_=int(RY(z_));q=np.where(fg[r_,620:1420])[0];ar=((q.max()+620-130)*1.5-1325)*S+.05 if len(q) else np.nan;m_=(np.abs(V1[:,2]-z_)<.005);row=[z_,ar]
            for x_ in (0.,.02,.035,.05): mm_=m_&(np.abs(np.abs(V1[:,0])-x_)<.005);row.append(-V1[mm_,1].min() if mm_.any() else np.nan)
            o_9.append(row)
        print('높이  원화옆  모델x0  x20 x35 x50 (mm)');[print('%.3f '%r_[0],' '.join('%4.0f'%(v*1000) for v in r_[1:])) for r_ in o_9]
    FS={**({'nose':.96,'nose_wide':.88} if RC.get('sex')=='f' else {}),**RC.get('face_shape',{})};SHT0=bool(RC['art'].get('face_sheet'))
    def reshape(V):   # 그림 좌표는 그대로 두고 생김새만 조금 바꾼다
        V=V.copy();z=V[:,2];s=lambda a,b:(lambda q:q*q*(3-2*q))(np.clip((z-a)/(b-a),0,1));ey=1.654;f=np.clip((-V[:,1]-.03)/.06,0,1)
        V[:,0]*=1+(FS.get('jaw',1)-1)*(1-s(1.50,1.64))*s(1.47,1.51)+(FS.get('wide',1)-1)*s(1.52,1.60)
        low=np.clip((ey-z)/.14,0,1)*s(1.49,1.53);V[:,2]-=(FS.get('long',1)-1)*.14*low*f
        nz_=np.exp(-((z-1.60)/.030)**2)*np.exp(-(V[:,0]/.024)**2)*(V[:,1]<-.14);V[:,1]-=(FS.get('nose',1)-1)*.040*nz_;V[:,0]*=1+(FS.get('nose_wide',1)-1)*nz_;return V
    if RC.get('paint_face',True) or RC['art'].get('face_sheet'):
        up0,lo0=BROW;bx=-up0[:,0]*S;mz=Z((up0[:,1]+lo0[:,1])/2);hz_=np.maximum((lo0[:,1]-up0[:,1])/2*S,.002);o_=np.argsort(bx);ax=np.abs(V1[:,0]);zc=np.interp(ax,bx[o_],mz[o_]);hh=np.interp(ax,bx[o_],hz_[o_]);inx=np.clip((ax-bx.min()+.002)/.004,0,1)*np.clip((bx.max()+.002-ax)/.006,0,1);V1=V1+np.array([0,-1,.25])*(.0034*np.exp(-((V1[:,2]-zc)/(hh*1.15))**4)*inx*(V1[:,1]<-.10))[:,None]
    if SHT0:
        from scipy.ndimage import gaussian_filter as gf_
        zm=next(Z(r_) for p_,(f_,s_,r_) in L if p_==(0,.157,1.561) or p_==(0,.155,1.568));mb_=(np.abs(V1[:,0])<.046)&(np.abs(V1[:,2]-zm)<.026)&(V1[:,1]<-.09);gx=((V1[:,0]+.05)/.0012).astype(int).clip(0,83);gz=((V1[:,2]-zm+.03)/.0012).astype(int).clip(0,49);HM=np.full((84,50),9.);np.minimum.at(HM,(gx[mb_],gz[mb_]),V1[mb_,1]);ok_=HM<5;HM=np.where(ok_,HM,0);ww_=gf_(ok_*1.,2.6)+1e-6;HM=gf_(HM,2.6)/ww_
        hx_=HM[gx,gz];dp=V1[:,1]-hx_;wm=mb_*np.clip((.046-np.abs(V1[:,0]))/.012,0,1)*np.clip((.026-np.abs(V1[:,2]-zm))/.009,0,1);front=dp<.0085;V1=V1.copy();V1[:,1]+=np.where(front,-dp*wm,.006*wm)
        fc_=np.cross(V1[Fh[:,1]]-V1[Fh[:,0]],V1[Fh[:,2]]-V1[Fh[:,0]]);out9=(fc_*N[Fh].mean(1)).sum(1);ms=np.median(np.sign((fc_*(V1[Fh].mean(1)-[0,-.05,1.65])).sum(1)));inm=(wm[Fh].min(1)>.05)&(np.abs(fc_[:,1])<np.linalg.norm(fc_,axis=1)*2);bad_=inm&(fc_[:,1]*ms>-1e-9);Fh=Fh.copy();Fh[bad_]=Fh[bad_][:,::-1]
        k9=np.round(V0,5);_,iv9=np.unique(k9,axis=0,return_inverse=True);iv9=iv9.ravel();n9=vnorm(V1,Fh);a9=np.zeros((iv9.max()+1,3));np.add.at(a9,iv9,n9);N2_=nz(a9[iv9]);N2_*=np.sign((N2_*N).sum(1)+1e-9)[:,None];flat=nz(np.stack([V1[:,0]*6,np.full(len(V1),-1.),(V1[:,2]-zm)*3],1));N=nz(N2_*(1-.75*wm[:,None])+flat*.75*wm[:,None])
    if EAOK is not None: JAO=JAO*EAOK
    if EAR and HPEAR(RC) and not OWNEAR(RC):   # 귀에 닿는 면은 점을 나눠 원화 귀 조각 그림만 짚게 한다(뺨·머리 그림과 섞이지 않는다)
        fe=on8[Fh].any(1);old=np.unique(Fh[fe]);mp9=-np.ones(len(V1),int);mp9[old]=np.arange(len(old))+len(V1);e8v=V1[ERV];lo8,hi8=np.percentile(e8v,1,axis=0),np.percentile(e8v,99,axis=0);fa=(V1[old][:,1]-hi8[1])/(lo8[1]-hi8[1]);fb8=(hi8[2]-V1[old][:,2])/(hi8[2]-lo8[2]);ew,eh=EAR[5]-EAR[4],EAR[1]-EAR[0];pad=34;wn=np.maximum(ES[old],(CAN8[old]*1.))[:,None]
        Fh=Fh.copy();Fh[fe]=mp9[Fh[fe]];V1=np.concatenate([V1,V1[old]]);V0=np.concatenate([V0,V0[old]]);ES=np.concatenate([ES,ES[old]]);N=np.concatenate([N,N[old]]);Wh=list(Wh)+[Wh[i] for i in old];JAO=np.concatenate([JAO,JAO[old]]);c8=col[old].copy();c8[:,0]=0;col=np.concatenate([col,c8]);uf=np.concatenate([uf,uf[old]]);us=np.concatenate([us,(np.stack([10+pad+fa*ew,10+pad+fb8*eh],1)*wn+(us[old]*[W_,H_]-[EAR[4],EAR[0]]+10+pad)*(1-wn)).clip([11,11],[8+ew+2*pad,8+eh+2*pad])/[W_,H_]])
    add('face',reshape(V1)*KX,Fh,Wh,uf,N,uv2=us,col=np.stack([col[:,0],JAO,col[:,2]],1))
    # 목 아래 잇기: 목 끝 단면에서 아래로 살을 더 내린다(깃이 벌어져도 속이 비어 보이지 않게)
    _,iw7=np.unique(V1.round(5),axis=0,return_inverse=True);iw7=iw7.ravel();g7_=iw7[Fh];ec7={}
    for t_ in range(len(Fh)):
        for k_ in range(3): a_,b_=g7_[t_][k_],g7_[t_][(k_+1)%3];ec7.setdefault((min(a_,b_),max(a_,b_)),[]).append((Fh[t_][k_],Fh[t_][(k_+1)%3]))
    be7=[e[0] for e in ec7.values() if len(e)==1 and V1[e[0][0],2]<1.505 and V1[e[0][1],2]<1.505]
    if len(be7)>8:
        ids=np.unique(np.array(be7));mp7={v:i for i,v in enumerate(ids)};P7=V1[ids];c7=P7.mean(0);n7_=len(ids);rl7=np.hypot(P7[:,0]-c7[0],P7[:,1]-c7[1]);lm7=float(np.median(rl7))*1.12;kk7=np.minimum(1,lm7/np.maximum(rl7,1e-4))[:,None];P7b=c7+(P7-c7)*np.hstack([kk7,kk7,np.ones_like(kk7)]);R7=[P7,P7b*[1,1,1]+[0,0,-.035],(P7b-c7)*[.97,.97,1]+c7+[0,.004,-.085]];V7=np.concatenate(R7);F7=[]
        for a_,b_ in be7:
            for L_ in (0,1): i0,i1=mp7[a_]+L_*n7_,mp7[b_]+L_*n7_;F7+=[[i1,i0,i0+n7_],[i1,i0+n7_,i1+n7_]]
        add('face',reshape(V7)*KX,np.array(F7),[Wh[i] for i in ids]*3,np.tile(uf[ids],(3,1)),np.tile(N[ids],(3,1)),uv2=np.tile(us[ids],(3,1)),col=np.stack([np.tile(col[ids,0],3),np.repeat([.95,.72,.5],n7_),np.ones(3*n7_)],1));print('목 아래 이음: 점 %d'%n7_)
    EARP.clear()
    for sg9,(c11,xo9) in (EARC.items() if EAR and OWNEAR(RC) else ()):
        EV,EF,eu,ea=own_ear(EAR,c11,xo9,LITE);EV=EV*[sg9,1,1];en=vnorm(EV,EF);f_=(np.cross(EV[EF[:,1]]-EV[EF[:,0]],EV[EF[:,2]]-EV[EF[:,0]])[:40,0]*sg9).mean()
        if f_<0: EF=EF[:,::-1]
        if en[0,0]*sg9<0: en=-en
        yz=EV[:,1:];hq=lambda y,z:np.c_[np.ones(len(y)),y,z-1.62,y*y,(z-1.62)**2,y*(z-1.62)]@c11;h_=hq(yz[:,0],yz[:,1]);hn=nz(np.stack([np.full(len(EV),sg9),-(hq(yz[:,0]+1e-3,yz[:,1])-h_)/1e-3,-(hq(yz[:,0],yz[:,1]+1e-3)-h_)/1e-3],1));kf=np.clip(1-(np.abs(EV[:,0])-h_-.001)/.005,0,1)[:,None]*(ea>.95)[:,None];en=nz(en*(1-kf)+hn*kf)   # 앞쪽 이음은 볼과 같은 빛을 받게
        EARP.append(EV);add('face',reshape(EV)*KX,EF,[{'head':1.}]*len(EV),eu,en,uv2=eu,col=np.stack([np.zeros(len(EV)),ea,np.ones(len(EV))],1));print('귀 새로 세움: 점 %d, 바깥 %.0fmm'%(len(EV),np.abs(EV[:,0]).max()*1000))
    for s9,E9 in EYEP.items():   # 눈꺼풀 테: 위는 속눈썹 그늘, 아래는 살색
        c9_,t9_,R9_=E9[0],E9[1],E9[2];SV,SF,SN=lid_strip(E9);n4=len(t9_);tr_=np.tile(t9_,4);u8=np.clip(np.sin(tr_)*2.2,0,1);rr_9=np.tile(R9_,4)*(1.14-.13*u8);su=np.stack([FX(c9_[0]+rr_9*np.cos(tr_))/W_,RY(c9_[1]+rr_9*np.sin(tr_)+.0007*u8-.0035*(1-u8))/H_],1);up9=np.clip(np.sin(tr_)*1.6,0,1);dk=np.repeat([1.,1.,.80,.60],n4);ao9=np.where(up9>0,1-(1-dk)*(.4+.6*up9),1-(1-dk)*.55)
        if (np.cross(SV[SF[:,1]]-SV[SF[:,0]],SV[SF[:,2]]-SV[SF[:,0]])*SN[SF[:,0]]).sum()<0: SF=SF[:,::-1]
        add('face',reshape(SV)*KX,SF,[{'head':1.}]*len(SV),su,SN,uv2=su,col=np.stack([np.ones(len(SV)),ao9,np.ones(len(SV))],1))
    # 눈알
    EYE_RIM[0]=RC.get('face_shape',{}).get('eye_rim',.976);e,ef,_=B['eyes'];
    for s in (1,-1):
        m=e[:,0]*s>0;c=e[m].mean(0);Fe=ef[m[ef].all(1)];u=np.unique(Fe);mp=-np.ones(len(e),int);mp[u]=np.arange(len(u))
        ce=np.array([s*EYE_X*S,-(DX(EYE_SX)-.0195),Z(434)]);P0=(e[u]-c)*1.42+ce;P0,ff,n,cs_,Rs_=ball(P0,LITE)
        if s in EYEP: P0,ff,n=eye_patch(EYEP[s],LITE)
        
        if (np.cross(P0[ff[:,1]]-P0[ff[:,0]],P0[ff[:,2]]-P0[ff[:,0]])*n[ff[:,0]]).sum()<0:ff=ff[:,::-1]
        if RC.get('paint_face',True) or RC['art'].get('face_sheet'): k_=(EYE_BOX[1][0]-382)*.62*1.5*S;u_=(P0[:,0]-s*(EYE_BOX[1][0]-382)*1.5*S)/(2*k_)+.5;uv=np.stack([np.clip(u_,0.004,.996)*.5+(0 if s>0 else .5),np.clip(.5-(P0[:,2]-Z(435))/(2*k_),0,1)],1)
        else: uv=np.stack([(P0[:,0]-ce[0])/.0405+.5,.5-(P0[:,2]-ce[2])/.0405],1)
        add('eye',P0*KX,ff,HW,uv,n)
    # 얼굴 그림: 눈 자리를 살빛으로 메운다
    face=img.copy();mk=np.zeros((H_,W_),np.uint8)
    ART_EYE=face.copy();SHT=bool(RC['art'].get('face_sheet')) or RC.get('paint_face',True)
    for cx,cy,rx,ry in EYE_BOX: cv2.ellipse(mk,(int(cx),int(cy)+PAD),(int(rx*(.74 if SHT else 1)),int(ry*(.62 if SHT else 1))),0,0,360,255,-1);cv2.ellipse(mk,(int(cx),int(cy)+PAD+1),(int(rx*(.90 if SHT else 1)),int(ry*(.86 if SHT else 1))),0,0,180,255,-1)
    face=cv2.inpaint(cv2.cvtColor(face,cv2.COLOR_RGB2BGR),mk,7,cv2.INPAINT_TELEA);face=cv2.cvtColor(face,cv2.COLOR_BGR2RGB)
    er=cv2.erode(fg.astype(np.uint8),np.ones((5,5)))>0;face=fill(er,face)
    if SHT:
        ae=ART_EYE.astype(np.float32);sp8=ae.max(2)-ae.min(2);lu8=ae@np.array([.3,.59,.11],np.float32);bx=np.zeros((H_,W_),np.uint8)
        for cx,cy,rx,ry in EYE_BOX: cv2.ellipse(bx,(int(cx),int(cy)+PAD),(int(rx*1.12),int(ry*1.10)),0,0,360,1,-1)
        wt8=((sp8<72)&(lu8>92)&(bx>0)).astype(np.uint8);wt8=cv2.morphologyEx(wt8,cv2.MORPH_OPEN,np.ones((2,2)));op8=cv2.morphologyEx((wt8|(mk>0).astype(np.uint8)),cv2.MORPH_CLOSE,np.ones((7,7)))&bx;ol8=cv2.dilate(wt8,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))|(mk>0).astype(np.uint8);lash=(lu8<70)&(mk==0);yl8=np.zeros((H_,W_),bool)
        for cx,cy,rx,ry in EYE_BOX: yl8[:int(cy+PAD-ry*.18),max(int(cx-rx*1.3),0):int(cx+rx*1.3)]=True
        ol8=ol8|((lash&~yl8)&(bx>0)).astype(np.uint8);lash&=yl8
        for cx,cy,rx,ry in EYE_BOX:   # 눈 구멍 안쪽에 걸친 속눈썹 조각은 지운다: 눈 윗선보다 아래에 있는 것
            gb=np.zeros((H_,W_),np.uint8);cv2.ellipse(gb,(int(cx),int(cy)+PAD),(int(rx*1.15),int(ry*1.15)),0,0,360,1,-1);wy,wx=np.where((gb>0)&(wt8>0))
            if len(wx)<30: continue
            xl,xr=np.percentile(wx,[2,98]);cols=np.arange(int(xl),int(xr)+1);tp=np.array([wy[np.abs(wx-c)<2].min() if (np.abs(wx-c)<2).any() else np.nan for c in cols],float);g_=~np.isnan(tp)
            if g_.sum()<6: continue
            tp=np.interp(cols,cols[g_],tp[g_]);hl=np.polyfit(cols,tp,2);ln=np.minimum(np.polyval(hl,cols),tp)
            for c,t_ in zip(cols,ln): q_=np.arange(int(t_)-1,min(int(cy+PAD+ry*1.1),H_));lash[q_,c]=False;ol8[q_[(gb[q_,c]>0)],c]=1
        op8=(cv2.morphologyEx(ol8,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(9,9)))&(~lash).astype(np.uint8));bad=cv2.dilate((lash|((sp8<72)&(bx>0))).astype(np.uint8),np.ones((3,3)))>0
        if EYEH:
            op8=np.zeros((H_,W_),np.uint8)
            for p_ in EYEH.values(): cv2.fillPoly(op8,[p_.round().astype(np.int32)],1)
            op8=cv2.dilate(op8,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)))&(~((lu8<84)&(sp8<80))).astype(np.uint8)
            sd6=np.zeros((H_,W_),np.uint8)
            for cx,cy,rx,ry in EYE_BOX:
                if cx>620: cv2.ellipse(sd6,(int(cx),int(cy)+PAD),(int(rx*1.1),int(ry*1.05)),0,0,360,1,-1)
            op8|=(ol8>0).astype(np.uint8)&(~lash).astype(np.uint8)
            n_6,l_6,s_6,_=cv2.connectedComponentsWithStats(((lu8<112)&(np.arange(W_)[None]>620)).astype(np.uint8))
            for cx,cy,rx,ry in EYE_BOX:   # 옆 그림의 속눈썹 선은 지운다
                if cx>620:
                    z6=np.zeros((H_,W_),np.uint8);cv2.ellipse(z6,(int(cx),int(cy)+PAD),(int(rx*1.6),int(ry*1.25)),0,0,360,1,-1);ids=[i for i in np.unique(l_6[z6>0]) if i and s_6[i,4]<900];op8|=cv2.dilate((np.isin(l_6,ids)&(z6>0)).astype(np.uint8),np.ones((5,5)))
        good=(~bad)&(op8==0)&(lu8>120)&(sp8>72)&fg;gw=cv2.GaussianBlur(good.astype(np.float32),(0,0),9)+1e-5;sk7=cv2.GaussianBlur(ae*good[...,None],(0,0),9)/gw[...,None];g3=good.astype(np.float32);gw3=cv2.GaussianBlur(g3,(0,0),26)+1e-5;sk3=cv2.GaussianBlur(ae*good[...,None],(0,0),26)/gw3[...,None];kw=np.clip((gw-.03)/.12,0,1)[...,None];sk7=sk7*kw+sk3*(1-kw);o8=cv2.GaussianBlur(op8.astype(np.float32),(0,0),1.1)[...,None];face=np.clip(ART_EYE*(1-o8)+sk7*.93*o8,0,255).astype(np.uint8);face=fill(er,face)
        for p_ in EYEH.values():   # 윗눈꺼풀: 눈 선과 속눈썹 사이 지저분한 자리를 속눈썹 색으로 이어 칠한다
            x0_,x1_=p_[:,0].min(),p_[:,0].max();cx_=np.arange(int(x0_)-1,int(x1_)+2);up_9=p_[p_[:,1]<=p_[[p_[:,0].argmin(),p_[:,0].argmax()],1].max()+.5];o_9=np.argsort(up_9[:,0]);yo=np.interp(cx_,up_9[o_9,0],up_9[o_9,1]);dk9=(lu8<62);yt=[]
            for c,y_ in zip(cx_,yo):
                yy=int(round(y_))+1;top=np.nan;gap=0
                while yy>y_-8 and gap<3:
                    if dk9[yy,c]: top=yy;gap=0
                    else: gap+=1
                    yy-=1
                yt.append(top)
            yt=np.array(yt);g_=~np.isnan(yt)
            if g_.sum()<8: continue
            hi=np.interp(cx_,cx_[g_],(yo-yt)[g_]).clip(1.5,4.);hi=gaussian_filter1d(np.minimum(hi,np.median(hi)*1.6),3.);q_=np.linspace(-1,1,len(cx_));hi=hi*np.clip((1-np.abs(q_))/.10,.35,1);poly=np.concatenate([np.stack([cx_,yo-hi],1),np.stack([cx_,yo+2.],1)[::-1]]);m4=np.zeros((H_*4,W_*4),np.uint8);cv2.fillPoly(m4,[(poly*4).round().astype(np.int32)],255);al4=cv2.resize(m4,(W_,H_),interpolation=cv2.INTER_AREA).astype(np.float32)/255;lc=np.percentile(ART_EYE[dk9&(al4>.5)],65,axis=0) if (dk9&(al4>.5)).sum()>10 else np.array([40,24,20.]);face=(face*(1-al4[...,None])+lc*al4[...,None]).clip(0,255).astype(np.uint8)
        print('그림 눈 흔적 지움:',int(op8.sum()),'점')
    if RC['art'].get('face_sheet'):   # 이마에 드리운 앞머리 그림은 살빛으로(머리카락은 입체가 따로 있다)
        by=int(np.min(BROW[0][:,1])/1.5)+PAD;bi=int(np.max(BROW[1][:,1])/1.5)+PAD;yy_,xx_=np.mgrid[:H_,:W_];drk=cv2.dilate((lum<150).astype(np.uint8),np.ones((15,15)))>0
        zone=((np.abs(xx_-382)<128)|((xx_>1105+EAR_DX/2)&(xx_<1292)))&(yy_<by-2)&(yy_>by-135)
        hb0=face_hb();rw_=hb0[290+PAD-24:290+PAD-4];fx_=np.where(rw_[:,:620].mean(0)>.5)[0];XI=(np.abs(fx_-382).min()-1) if len(fx_) else 128;sx9=np.where(rw_[:,620:1420].mean(0)>.5)[0];XH=(sx9.max()+620+2) if len(sx9) else SX(.05);XIr=np.full(H_,float(XI));XHr=np.full(H_,float(XH))
        for r_ in range(290+PAD-22,0,-1):   # 줄마다 원화 헤어선을 따라간다(세로로 뚝 잘리지 않게)
            q=np.where(hb0[r_,:620])[0];q=np.abs(q-382);q=q[q>XI*.55];XIr[r_]=np.clip((q.min()-1) if len(q) else XI,XIr[r_+1]-1.,XIr[r_+1]+.5);q=np.where(hb0[r_,620:1420])[0]+620;q=q[q<XH+55];XHr[r_]=np.clip((q.max()+2) if len(q) else XH,XHr[r_+1]-.5,XHr[r_+1]+1.)
        XIr=gaussian_filter1d(XIr,2.);XHr=gaussian_filter1d(XHr,2.);XI=XIr[:,None];XH=XHr[:,None];zone=(cv2.dilate(hb0.astype(np.uint8),np.ones((17,17)))>0)&(yy_<290+PAD-14)&(((xx_<620)&(np.abs(xx_-382)<XI))|((xx_>XH)&(xx_<1420)));drk=zone&((lum<165)|(cv2.dilate(hb0.astype(np.uint8),np.ones((11,11)))>0));keepb=np.zeros((H_,W_),np.uint8)
        n8,l8,s8,_=cv2.connectedComponentsWithStats(((lum<105)&~hb0&(yy_>by-14)&(yy_<290+PAD+40)).astype(np.uint8));keepb=cv2.dilate(np.isin(l8,[i for i in range(1,n8) if s8[i,4]>250]).astype(np.uint8),np.ones((7,7)))>0;zone&=~keepb;drk&=~keepb
        src=(zone&~drk&er)|(((np.abs(xx_-382)<40)|((xx_>1180)&(xx_<1262)))&(yy_>by-6)&(yy_<by+2)&~drk&er);ws_=cv2.GaussianBlur(src.astype(np.float32),(0,0),22)+1e-4;fl_=cv2.GaussianBlur(face.astype(np.float32)*src[...,None],(0,0),22)/ws_[...,None];md_=np.median(face[src],0) if src.sum()>200 else np.array([226,150,106.]);cf=np.clip(ws_/.10,0,1)[...,None];fl_=fl_*cf+md_*(1-cf)
        zd=(zone&drk).astype(np.float32);kp=cv2.GaussianBlur((hb0&~zone&(yy_<290+PAD)&((np.abs(xx_-382)>=XI)|(xx_>620))&((xx_<=XH)|(xx_<620))).astype(np.float32),(0,0),1.);a_=(cv2.GaussianBlur(zd,(0,0),5)*(1-kp))[...,None];face=np.clip(face*(1-a_)+fl_*a_,0,255).astype(np.uint8)
    if (RC.get('palette') or {}).get('hair_ramp'): yy_,xx_=np.mgrid[:H_,:W_];yy_=yy_-PAD;ok_=np.where(xx_<700,(yy_<277)|(np.abs(xx_-382)>122),(yy_<277)|(xx_<1115));hm_=cv2.GaussianBlur((hair&ok_).astype(np.float32),(0,0),1.5)[...,None];face=(face*(1-hm_)+ramp(face,RC)*hm_).astype(np.uint8)
    bd=float(RC['parts'].get('hair',{}).get('beard',0))   # 수염 자국~짧은 수염: 턱과 코 밑을 어둡게
    if bd>0:
        yy,xx=np.mgrid[:H_,:W_].astype(np.float32);yy=yy-PAD;fm=np.zeros((H_,W_),np.float32);rows=lambda y:np.clip((y-392)/40,0,1)
        u=np.abs(xx-382)/150;jaw=np.clip((yy-(372+70*np.clip(1-u,0,1)))/22,0,1)*np.clip((560-yy)/18,0,1)*(xx<700);mus=np.exp(-((yy-396)/13)**2)*np.clip(1.15-np.abs(xx-382)/72,0,1)*(xx<700);lip=np.exp(-((yy-421)/12)**4)*np.clip(1.2-np.abs(xx-382)/62,0,1)*(xx<700)
        sx_=(xx-1160)/130;js=np.clip((yy-(330+105*np.clip((xx-1085)/190,0,1)))/20,0,1)*np.clip((548-yy)/16,0,1)*np.clip((xx-1055)/16,0,1)*(xx>900);ls=np.exp(-((yy-421)/12)**4)*np.clip((xx-1228)/12,0,1);ms=np.exp(-((yy-396)/13)**2)*np.clip((xx-1222)/12,0,1)
        k=np.clip(np.maximum(jaw,mus)*(1-.9*lip)+np.maximum(js,ms)*(1-.9*ls),0,1);rg=np.random.default_rng(3).normal(size=(H_,W_)).astype(np.float32);rg=cv2.GaussianBlur(rg,(0,0),sigmaX=.9,sigmaY=2.6);rg/=rg.std();hcol=np.array(PAL_[ 'hair_dark'],np.float32);k=cv2.GaussianBlur(k.astype(np.float32),(0,0),3)*bd;face=np.clip(face*(1-k[...,None])+(hcol*(1+.22*rg[...,None]))*k[...,None],0,255).astype(np.uint8)
    bimg=face.copy()
    if RC['art'].get('face_sheet'): hm9=cv2.GaussianBlur((face_hb()&hair).astype(np.float32),(0,0),.8)[...,None];bimg=np.clip(bimg*(1-hm9)+fill(cv2.erode((face_hb()&hair).astype(np.uint8),np.ones((3,3)))>0,img)*hm9,0,255).astype(np.uint8)   # 머리 가닥은 원화 머리 그림 그대로
    cv2.imwrite(OUT+'brow.png',cv2.cvtColor(bimg,cv2.COLOR_RGB2BGR))
    if not SHT:
        bm_=np.zeros((H_,W_),np.uint8);up,lo=BROW;ys_=np.r_[up[:,1],lo[:,1]]/1.5+PAD;xs_=-np.r_[up[:,0],lo[:,0]]/1.5;y0_,y1_=int(ys_.min()-6),int(ys_.max()+5);x0_,x1_=int(xs_.min()-7),int(xs_.max()+7);bm_[y0_:y1_,382-x1_:382-x0_]=255;bm_[y0_:y1_,382+x0_:382+x1_]=255;bm_[y0_:y1_,int(SX(-np.interp(x1_*S*1.5,[0,1],[0,0])) if False else 1160+EAR_DX/3):1280]=255;bm_=cv2.bitwise_and(bm_,cv2.dilate(((lum<128)).astype(np.uint8)*255,np.ones((9,9))));face=cv2.inpaint(face,bm_,9,cv2.INPAINT_TELEA);sm_=cv2.GaussianBlur(face,(0,0),5);bk_=cv2.GaussianBlur((bm_>0).astype(np.float32),(0,0),3)[...,None];face=(face*(1-bk_)+sm_*bk_).astype(np.uint8)
    if SHT:   # 눈알용 그림: 원화 눈을 잘라 속눈썹 그늘까지 살린다
        ex_=EYE_BOX[1][0]-382;rad=int(ex_*.62);c_=ART_EYE[290+PAD-rad:290+PAD+rad,int(382+ex_)-rad:int(382+ex_)+rad];c2_=ART_EYE[290+PAD-rad:290+PAD+rad,int(382-ex_)-rad:int(382-ex_)+rad];up_=lambda q:cv2.resize(q,(512,512),interpolation=cv2.INTER_LANCZOS4);both=np.hstack([up_(c_),up_(c2_)]);b_=cv2.GaussianBlur(both,(0,0),2.2);both=np.clip(both.astype(float)*1.7-b_*.7,0,255);hs=both.max(2)-both.min(2);wh_=np.clip((70-hs)/40,0,1)*np.clip((both.mean(2)-110)/60,0,1);yy9=np.linspace(0,1,both.shape[0])[:,None];both=np.clip(both*(1-wh_[...,None]*(1-RC.get('face_shape',{}).get('sclera',.66)*(.80+.20*np.clip((yy9-.34)/.22,0,1)))[...,None]),0,255);
        for o_ in (0,512):   # 눈동자 크기를 재고 바깥은 매끈한 흰자로
            e_=both[:,o_:o_+512].astype(float);l_=e_@[.3,.59,.11];row=l_[250:300].mean(0);sc_=np.percentile(e_[200:330].reshape(-1,3)[(e_[200:330].max(2)-e_[200:330].min(2)).ravel()<60],75,axis=0) if ((e_[200:330].max(2)-e_[200:330].min(2))<60).sum()>200 else np.array([235,226,220.]);thr=(row[236:276].mean()+sc_@[.3,.59,.11])/2;R0=256
            a0_=256;b0_=256
            while a0_>20 and row[a0_]<thr: a0_-=1
            while b0_<492 and row[b0_]<thr: b0_+=1
            ir_=np.clip((b0_-a0_)/2*1.06,72,150);cx_=(a0_+b0_)/2;yy9,xx9=np.mgrid[:512,:512];yb_=262
            while yb_<430 and l_[yb_,int(cx_)-14:int(cx_)+14].mean()<thr: yb_+=1
            if yb_<=264 or (b0_-a0_)<136:   # 밝은 눈동자(연두·하늘·회색)는 어두운 정도로 못 찾는다: 안쪽이 바깥보다 어둡고 진한 동그라미를 찾는다
                sm9=cv2.GaussianBlur((l_-.9*(e_.max(2)-e_.min(2))).astype(np.float32),(0,0),3);an9=np.radians(np.r_[np.arange(-8,62,5),np.arange(118,189,5)]);ca9,sa9=np.cos(an9),np.sin(an9);bst=None
                for r_ in range(54,132,4):
                    for cy9 in range(206,312,5):
                        for cx9 in range(206,308,6):
                            gi=[sm9[np.clip(cy9+sa9*q_,0,511).astype(int),np.clip(cx9+ca9*q_,0,511).astype(int)] for q_ in (r_-9,r_+9)];g_9=np.clip(gi[1]-gi[0],-40,70);sc9=g_9.mean()+.5*np.percentile(g_9,25)
                            if bst is None or sc9>bst[0]: bst=(sc9,cx9,cy9,r_)
                if bst[0]>12: cx_,ir_,yb_=bst[1],max(bst[3]*1.03,60),bst[2]+bst[3]*1.03-2;print('밝은 눈동자: 동그라미로 찾음 가운데 (%d,%d) 반지름 %d 뚜렷함 %.0f'%(cx_,bst[2],bst[3],bst[0]))
                if os.environ.get('EYEDBG'): cv2.imwrite('/dev/shm/eyeraw%d.png'%o_,cv2.cvtColor(np.clip(e_,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
            ir_=min(ir_,150);cy_=yb_-ir_+2;d9=np.hypot(xx9-cx_,yy9-cy_)
            # 눈꺼풀에 가린 눈동자 위쪽은 아래쪽을 뒤집어 잇는다
            fl9=e_[np.clip((2*cy_-yy9),0,511).astype(int),xx9];top=np.clip((cy_-.45*ir_-yy9)/12,0,1)[...,None];iris=e_;m9=np.clip((ir_-d9)/5,0,1)[...,None];white=np.maximum(sc_,[222,214,210])*RC.get('face_shape',{}).get('white',.84)*(1-.38*np.clip((cy_-.25*ir_-yy9)/130,0,1))[...,None]*(1-.14*np.clip((np.abs(xx9-256)-150)/100,0,1))[...,None];lim=1-.35*np.clip((d9-ir_*.84)/(ir_*.16),0,1)[...,None]
            lid=np.clip((cy_-.42*ir_-yy9)/(.30*ir_),0,1)[...,None]*np.clip((ir_*2.1-np.abs(xx9-cx_))/(ir_*.5),0,1)[...,None];both[:,o_:o_+512]=((iris*lim)*m9+white*(1-m9))*(1-lid)+e_*lid
        cv2.imwrite(OUT+'eye.png',cv2.cvtColor(np.clip(both,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR));EYE_ART=rad*1.5*S
    if EAR and HPEAR(RC):   # 귀 색 = 얼굴 피부색: 옆 그림의 귀 자리(선·그늘·붉은기)를 둘레 뺨·목의 살색으로 덮는다. 굴곡은 모양과 빛이 만든다
        hv=cv2.cvtColor(face.astype(np.uint8),cv2.COLOR_RGB2HSV);lm=face.astype(float)@[.3,.59,.11];yy8,xx8=np.mgrid[:H_,:W_];cxe,cye=(EAR[4]+EAR[5])/2,(EAR[0]+EAR[1])/2;rxe,rye=max(EAR[5]-EAR[4],(EAR[1]-EAR[0])*.62)/2,(EAR[1]-EAR[0])/2;d_=np.hypot((xx8-cxe)/(rxe*1.45),(yy8-cye)/(rye*1.28));inE=np.clip((1.02-d_)/.14,0,1)
        isk=(hv[...,0]<22)&(hv[...,1]>70)&(lm>115);src=isk&(d_>.98)&(d_<2.6)&(xx8>620)&(xx8<1420);src=cv2.erode(src.astype(np.uint8),np.ones((7,7))).astype(np.float32)
        tn=np.broadcast_to(np.median(face[isk].astype(float),0) if isk.any() else np.array([205.,160,130]),face.shape).astype(np.float32).copy()
        if src.sum()>200:
            md=np.median(face[src>0].astype(float),0);src*=(np.abs(face.astype(float)-md).max(2)<40);bw=cv2.GaussianBlur(src,(0,0),34);tn=cv2.GaussianBlur(face.astype(np.float32)*src[...,None],(0,0),34)/(bw[...,None]+1e-6);k_=np.clip(bw/.02,0,1)[...,None];tn=tn*k_+md*(1-k_)
            for sg_ in (18,9,4.5):   # 가까운 살일수록 그 자리 색을 그대로: 뺨의 색 변화가 귀 둘레까지 끊기지 않고 이어진다
                bq=cv2.GaussianBlur(src,(0,0),sg_);tq_=cv2.GaussianBlur(face.astype(np.float32)*src[...,None],(0,0),sg_)/(bq[...,None]+1e-6);kq=np.clip(bq/.30,0,1)[...,None];kq=kq*kq*(3-2*kq);tn=tn*(1-kq)+tq_*kq
            hp_=face.astype(np.float32)-cv2.GaussianBlur(face.astype(np.float32),(0,0),3.);gx0,gy0=int(cxe+rxe*2.2),int(cye+rye*.5);gs=40;gp=hp_[gy0-gs:gy0+gs,gx0-gs:gx0+gs]   # 뺨 피부결 한 조각을 거울처럼 이어 깐다
            if gp.shape[:2]==(2*gs,2*gs) and np.abs(gp).max()<40: gt=np.vstack([np.hstack([gp,gp[:,::-1]]),np.hstack([gp[::-1],gp[::-1,::-1]])]);GR9=np.tile(gt,(H_//(4*gs)+1,W_//(4*gs)+1,1))[:H_,:W_];tn=tn+GR9
            hairy=(lambda q:cv2.morphologyEx(q.astype(np.uint8),cv2.MORPH_OPEN,np.ones((9,9)))>0)(face_hb()&(lm<100)&(d_>.80));al=(inE*(1-cv2.GaussianBlur(hairy.astype(np.float32),(0,0),1.2)))[...,None];al=al*(0. if OWNEAR(RC) else 1.);face=np.clip(face*(1-al)+tn*al,0,255).astype(face.dtype)
            # 귀 뒤쪽은 머리카락: 같은 줄의 뒤쪽 머리를 옮겨 채운다
            hbk=face_hb()&(lm<110);hbk=cv2.erode(hbk.astype(np.uint8),np.ones((5,5)))>0;sh9=int(rxe*1.5);bk=(xx8<cxe+rxe*.02)&(xx8>cxe-rxe*2.2)&(yy8>cye-rye*1.35)&(yy8<cye+rye*1.04)&~((yy8>cye+rye*.45)&(xx8>cxe-rxe*.80))&~hbk;ox_=ear_outline(EAR) if OWNEAR(RC) else None;bk=bk&((xx8<cxe-rxe*.35)|(np.hypot((xx8-ox_[0])/ox_[2],(yy8-ox_[1])/ox_[3])<np.interp(np.arctan2((yy8-ox_[1])/ox_[3],(xx8-ox_[0])/ox_[2]),ox_[4],ox_[5],period=2*np.pi)*.90)) if ox_ else bk;from scipy.ndimage import distance_transform_edt as ed7
            ii7=ed7(~hbk,return_distances=False,return_indices=True);f0=face.copy();x7=np.clip(xx8-sh9,0,W_-1);o7=hbk[yy8,x7];hf7=np.where(o7[...,None],f0[yy8,x7],cv2.GaussianBlur(f0[ii7[0],ii7[1]],(0,0),1.2));a7=cv2.GaussianBlur(bk.astype(np.float32),(0,0),2.)[...,None];face=np.clip(face*(1-a7)+hf7*a7,0,255).astype(face.dtype);print('귀 색을 피부색으로 맞춤',md.round().astype(int).tolist())
    if EAR and HPEAR(RC):   # 원화 귀 조각: 머리카락·배경은 가까운 귀 살로 메우고, 밝기는 얼굴 피부에 맞춘다
        pad=34;x0e,y0e,ew,eh=EAR[4],EAR[0],EAR[5]-EAR[4],EAR[1]-EAR[0];hh8,ww8=int(eh+2*pad),int(ew+2*pad);M8=np.float32([[1,0,pad-x0e],[0,1,pad-y0e]]);ec=cv2.warpAffine(img,M8,(ww8,hh8),flags=cv2.INTER_LANCZOS4).astype(np.float32);h7=cv2.cvtColor(ec.clip(0,255).astype(np.uint8),cv2.COLOR_RGB2HSV);l7=ec@np.array([.3,.59,.11],np.float32);ok7=(h7[...,0]<22)&(h7[...,1]>70)&(l7>88);ok7=cv2.morphologyEx(ok7.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5)));n7,lb7,st7,_=cv2.connectedComponentsWithStats(ok7);ok7=cv2.erode((lb7==(1+st7[1:,4].argmax())).astype(np.uint8),np.ones((5,5)))>0 if n7>1 else ok7>0
        from scipy.ndimage import distance_transform_edt as ed6
        ix6=ed6(~ok7,return_distances=False,return_indices=True);ec=ec[ix6[0],ix6[1]];lq=ec[ok7]@np.array([.3,.59,.11],np.float32);med=np.median(ec[ok7][lq>=np.percentile(lq,55)],0);tgt=np.median(tn[int(cye-rye*.3):int(cye+rye*.9),int(cxe+rxe*.7):int(cxe+rxe*1.5)].reshape(-1,3).astype(float),0);tgt=tgt if tgt@[.3,.59,.11]>120 else md;ec=np.clip(ec*np.clip(tgt/med,.85,1.2),0,255);yq,xq=np.mgrid[:hh8,:ww8].astype(np.float32);fq=(xq-pad)/ew;gq=(yq-pad)/eh;dk_=cv2.GaussianBlur(cv2.dilate(((face.astype(float)@[.3,.59,.11])<135).astype(np.uint8),np.ones((9,9))).astype(np.float32),(0,0),2.)[...,None];fs_=(face*(1-dk_)+tn*dk_).astype(np.float32);tc=cv2.warpAffine(fs_,M8,(ww8,hh8),borderMode=cv2.BORDER_REPLICATE);rmp=lambda v,a,b:np.clip((v-a)/(b-a),0,1);mq=(1-rmp(fq,.84,1.0))*(1-rmp(gq,.95,1.03))*rmp(fq,-.06,-.04)*rmp(gq,-.10,-.04);tc=cv2.GaussianBlur(tc,(0,0),.7);tb=cv2.warpAffine(face.astype(np.float32),M8,(ww8,hh8),borderMode=cv2.BORDER_REPLICATE);kb=cv2.GaussianBlur(((fq<-.045)&(gq<1.02)).astype(np.float32),(0,0),.8)[...,None];tc=tc*(1-kb)+tb*kb;mq*=cv2.GaussianBlur(cv2.dilate(ok7.astype(np.uint8),np.ones((3,3))).astype(np.float32),(0,0),1.5);mq=cv2.GaussianBlur(mq.astype(np.float32),(0,0),1.2)[...,None];ec=ec*mq+tc*(1-mq);
        if OWNEAR(RC):   # 새 귀는 원화 그대로: 외곽선 밖만 안쪽 살로 메운다
            cx_,cy_,a_9,b_9,th_,qq_=ear_outline(EAR);yy_9,xx_9=np.mgrid[:hh8,:ww8];ex=(xx_9-pad+x0e-cx_)/a_9;ey=(yy_9-pad+y0e-cy_)/b_9;ins=np.hypot(ex,ey)<np.interp(np.arctan2(ey,ex),th_,qq_,period=2*np.pi)*.955;ins|=(ex>.45)&(np.abs(ey)<.9);raw8=cv2.warpAffine(img,M8,(ww8,hh8),flags=cv2.INTER_LANCZOS4,borderMode=cv2.BORDER_REPLICATE).astype(np.float32);ix5=ed6(~ins,return_distances=False,return_indices=True);ec=raw8[ix5[0],ix5[1]].clip(0,255)
        face=face.copy();face[10:10+hh8,10:10+ww8]=ec.astype(face.dtype);print('원화 귀 입힘 %dx%d, 색 보정'%(ww8,hh8),(tgt/med).round(2).tolist())
    SKIN_SHARP=RC.get('face_shape',{}).get('skin_sharp',.28 if RC.get('sex')=='f' else .45)   # 살결 또렷함: 크게 보면 거칠어 보여 낮춘다
    fu_=cv2.resize(face,None,fx=2,fy=2,interpolation=cv2.INTER_LANCZOS4);fb_=cv2.GaussianBlur(fu_,(0,0),2.4);cv2.imwrite(OUT+'face.png',cv2.cvtColor(np.clip(fu_.astype(float)*(1+SKIN_SHARP)-fb_*SKIN_SHARP,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
    # 눈동자 그림
    E=np.zeros((256,256,3),np.float32);yy,xx=np.mgrid[:256,:256];r=np.hypot(xx-128,yy-128)/256*.0405
    E[:]=(238,228,222);E*=np.clip(1.06-np.clip((110-yy)/110,0,1)*.55,0,1)[...,None];an=np.arctan2(yy-128,xx-128)
    ir=.0102;m=r<ir;base=np.array((RC.get('palette') or {}).get('iris',[38,98,178]),float)*(.72+.55*np.clip((yy-100)/90,0,1))[...,None]*(1+.10*np.sin(an*23))[...,None];E[m]=base[m];E[(r<ir)&(r>ir*.86)]=np.array((RC.get('palette') or {}).get('iris',[38,98,178]))*.40;E[r<ir*.47]=(8,9,16);E[np.hypot(xx-112,yy-108)<9]=(250,250,255)
    if not SHT: cv2.imwrite(OUT+'eye.png',cv2.cvtColor(np.clip(cv2.GaussianBlur(E,(0,0),1),0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
    # 눈썹: 원화 윤곽 그대로 도톰하게
    if not SHT:
        hv=V1;tr=cKDTree(hv[:,[0,2]][hv[:,1]<-.12]);hf=hv[hv[:,1]<-.12]
        for s in (1,-1):
            G=[];U=[];n_=22;t=np.linspace(0,1,n_);ui=lambda q:np.stack([np.interp(t*(len(q)-1),range(len(q)),q[:,0]),np.interp(t*(len(q)-1),range(len(q)),q[:,1])],1);a_,b_=ui(up),ui(lo)
            for v,h in ((0,-.001),(.12,.0055),(.35,.0078),(.65,.0078),(.9,.005),(1,-.001)):
                p=a_*(1-v)+b_*v;x=-p[:,0]*S;z=Z(p[:,1]);d,i=tr.query(np.stack([x,z],1),k=6);y=hf[i,1].min(1)-.0012;G.append(np.stack([x*s,y-h*np.interp(t,[0,.06,.85,1],[.5,1,1,.3])-.0008,z],1));U.append(np.stack([(130+(378-s*x/S)/1.5)/W_ if False else (130+(378+s*x/S)/1.5)/W_,(p[:,1]/1.5+PAD)/H_],1))
            G=np.array(G).reshape(-1,3);f=grid(6,n_);n=vnorm(G,f)
            if n[:,1].sum()>0:f=f[:,::-1];n=-n
            G=reshape(G)*[1,1,1]+[0,0,FS.get('brow_up',0.)];G[:,2]-=(np.abs(G[:,0])-.035)*FS.get('brow_soft',0.);add('brow',G*KX,f,HW,np.array(U).reshape(-1,2),n)
    # ===== 머리카락 =====
    HP=RC['parts'].get('hair',{});SC_=HP.get('locks')=='auto' and HP.get('sculpt',True)   # 조각 방식: 원화에서 바로 뜬다
    if SC_:   # 머리 덩어리만(눈썹·수염 빼고)
        HB=face_hb()
    hc=np.array([0,-.060,1.665]);hfill=fill(cv2.erode(hair.astype(np.uint8),np.ones((3,3)))>0)
    sm=(hfill if not SC_ else fill((cv2.erode(HB.astype(np.uint8),np.ones((7,7)))>0)&(cv2.GaussianBlur(lum.astype(np.float32),(0,0),1)<112)&(sat>12))).astype(np.float32)
    def radial(mask,cx,cz,sgn):  # 가운데에서 바깥 윤곽까지(세운 가닥은 깎는다)
        R=[]
        for a in np.linspace(-np.pi,np.pi,180,endpoint=False):
            t=np.arange(40,330.);X=(cx+sgn*np.sin(a)*t).astype(int);Y=(cz-np.cos(a)*t).astype(int);ok=(X>=0)&(X<W_)&(Y>=0)&(Y<H_);h=np.zeros(len(t),bool);h[ok]=mask[Y[ok],X[ok]];q=np.where(h)[0];R.append(t[q[-1]] if len(q) else 40)
        R=np.array(R);fine=RC_['parts'].get('hair',{}).get('locks')=='auto';k=(5,3,1.5) if fine else (13,9,3);R=maximum_filter1d(minimum_filter1d(R,k[0],mode='wrap'),k[1],mode='wrap');return gaussian_filter1d(R,k[2],mode='wrap')*1.5*S
    m1=hair.copy() if RC_['art'].get('face_sheet') else fg.copy();m1[:,620:]=0;m1[int(RY(1.655)):,:]=0;m2=hair.copy();m2[:,:620]=0;m2[:,1420:]=0
    rf=radial(m1,FX(0),RY(hc[2]),1);rs=radial(m2,SX(-hc[1]),RY(hc[2]),1);ag=np.linspace(-np.pi,np.pi,180,endpoint=False)
    def hull(v):
        x,d,z=v[...,0],-v[...,1],v[...,2];a=np.interp(np.arctan2(x,z),ag,rf,period=2*np.pi);b=np.interp(np.arctan2(d,z),ag,rs,period=2*np.pi)
        lowf=np.clip((-z-.05)/.3,0,1);a=a*(1-lowf)+RC['parts'].get('hair',{}).get('side',.090)*lowf
        return ((x*x+z*z/2)/a**2+(d*d+z*z/2)/b**2)**-.5
    nt,npn=((13,36) if LITE else (34,104)) if not SC_ else ((22,64) if LITE else (64,176));az=np.linspace(0,2*np.pi,npn,endpoint=False);G=np.zeros((nt,npn,3))
    X1=V1[:len(V0)][np.array([w.get('head',0)>.5 for w in Wh[:len(V0)]])&~(ES>.02)&~((np.abs(V0[:,0])>.0725)&(V0[:,2]>1.585)&(V0[:,2]<1.665)&(-V0[:,1]<.08))]-hc;Xn=nz(X1);Xl=np.linalg.norm(X1,axis=1)
    def skin(v):
        c=Xn@v;q=c>.985;return Xl[q].max() if q.any() else .09
    # 머리 선: 앞(0)→뒤(π). 이마는 V자, 귀 앞뒤는 원화대로
    hx=np.radians([0,14,30,44,58,72,84,97,112,130,155,180]);hz=np.radians([46,52,57,55,62,80,97,99,110,122,128,130]);
    if SC_: hz=np.radians([80,81,84,88,93,97,100,100,110,122,128,130])   # 이마까지 덮어 두고 원화 모양대로 오린다
    raw=lambda mask,cx,cz:(lambda R:gaussian_filter1d(R,1.0,mode='wrap')*1.5*S)(np.array([(lambda t,X,Y:(lambda ok:(lambda q:t[q[-1]] if len(q) else 40)(np.where(ok&mask[np.clip(Y,0,H_-1),np.clip(X,0,W_-1)])[0]))((X>=0)&(X<W_)&(Y>=0)&(Y<H_)))(np.arange(40,360.),(cx+np.sin(a)*np.arange(40,360.)).astype(int),(cz-np.cos(a)*np.arange(40,360.)).astype(int)) for a in ag]))
    wf_,ws2_=raw(m1,FX(0),RY(hc[2])),raw(m2,SX(-hc[1]),RY(hc[2]));ROUND=5 if RC['parts'].get('hair',{}).get('locks')=='auto' else 1
    SHR=.985 if SC_ else .925 if RC['parts'].get('hair',{}).get('locks')=='auto' and RC['parts']['hair'].get('chunks',True) else .985
    for rnd in range(ROUND):
        for k_,a in enumerate(az):
            aa=abs((a+np.pi)%(2*np.pi)-np.pi);low=np.interp(aa,hx,hz)
            for i in range(nt):
                t=i/(nt-1);ph=max(.01,low*t);v=np.array([np.sin(ph)*np.sin(a),-np.sin(ph)*np.cos(a),np.cos(ph)]);r=max(hull(v)*SHR,skin(v)+.009);edge=np.clip((1-t)/(.07 if aa<1.0 else .15),0,1);r=(skin(v)+.002)*(1-edge**.6)+r*edge**.6;G[i,k_]=hc+v*r
        G[1:-1]=gaussian_filter1d(gaussian_filter1d(G,.9,axis=1,mode='wrap'),.7,axis=0,mode='nearest')[1:-1]
        if rnd<ROUND-1:
            q=(G-hc).reshape(-1,3)
            for R_,w_,u,lim in ((rf,wf_,q[:,0],1.75),(rs,ws2_,-q[:,1],2.5)):
                an=np.arctan2(u,q[:,2]);rr=np.hypot(u,q[:,2]);b=((an+np.pi)/(2*np.pi)*180).astype(int)%180;M_=np.zeros(180);np.maximum.at(M_,b,rr);ok=M_>0;M_=np.interp(np.arange(180),np.where(ok)[0],M_[ok],period=180);k=np.clip(w_*(SHR/.985)/M_,.8,1.3);k=np.where(np.abs(ag)<lim,k,1.);R_*=gaussian_filter1d(k,1.2,mode='wrap')**.9
            if os.environ.get('HDBG'): print(rnd,'deg:목표/실제mm',[(int(np.degrees(ag[q_])),int(w_[q_]*1000),int(M_[q_]*1000)) for q_ in range(0,180,12)])
            if rnd==ROUND-2: print('머리 윤곽 오차 %.1fmm'%(np.mean(np.abs(w_-M_)[np.abs(ag)<1.6])*1000))
    Vh=G.reshape(-1,3);Fhh=grid(nt,npn,True);n=vnorm(Vh,Fhh)
    if ((Vh-hc)*n).sum()<0:Fhh=Fhh[:,::-1];n=-n
    RELIEF=True
    # 세 방향 그림을 한 장으로 굽는다
    TH,TW=768,1536;gi=np.linspace(0,nt-1,TH);gj=np.linspace(0,npn,TW,endpoint=False);Gw=np.concatenate([G,G[:,:1]],1);Nw=n.reshape(nt,npn,3);Nw=np.concatenate([Nw,Nw[:,:1]],1)
    mg=np.meshgrid(gi,gj,indexing='ij');P=np.stack([map_coordinates(Gw[...,c],mg,order=1,mode='nearest') for c in range(3)],-1);Nn=nz(np.stack([map_coordinates(Nw[...,c],mg,order=1,mode='nearest') for c in range(3)],-1))
    smp=lambda x,y:cv2.remap(sm,x.astype(np.float32),y.astype(np.float32),cv2.INTER_CUBIC,borderMode=cv2.BORDER_REPLICATE)
    a=smp(FX(P[...,0]),RY(P[...,2]));b=smp(SX(-P[...,1]),RY(P[...,2]));c=smp(BX(P[...,0]),RY(P[...,2]))
    wa=np.clip(-Nn[...,1]-HP.get('front',.02 if RC.get('sex')=='f' else .25),0,1)**2;wb=np.clip(np.abs(Nn[...,0])*.95+np.clip(Nn[...,2],0,1)*.55-.1,0,1)**2;wc=np.clip(Nn[...,1]-.25,0,1)**2;wa,wb,wc=[w_9**HP.get('sharp',3.) for w_9 in (wa,wb,wc)];s_=wa+wb+wc+1e-9   # 세 그림이 겹쳐 흐려지지 않게 한쪽을 또렷이
    T_=(a*wa[...,None]+b*wb[...,None]+c*wc[...,None])/s_[...,None];T8=cv2.cvtColor(ramp(np.clip(T_,0,255).astype(np.uint8),RC),cv2.COLOR_RGB2BGR)
    if SC_:
        sh_=cv2.GaussianBlur(T8,(0,0),1.6);T8=np.clip(T8.astype(float)*1.7-sh_*.7,0,255).astype(np.uint8);HF=HB.astype(np.float32);sm2_=lambda x,y:cv2.remap(HF,x.astype(np.float32),y.astype(np.float32),cv2.INTER_LINEAR)
        ma,mb=sm2_(FX(P[...,0]),RY(P[...,2])),sm2_(SX(-P[...,1]),RY(P[...,2]));azd=np.degrees(np.arctan2(np.abs(P[...,0]),-(P[...,1]-hc[1])));kz9=np.clip((azd-30)/40,0,1);kz9=kz9*kz9*(3-2*kz9);al=cv2.GaussianBlur((ma*(1-kz9)+mb*kz9).astype(np.float32),(0,0),5) if HP.get('soft_cut',RC.get('sex')=='f') else np.where(azd<34,ma,np.where(azd<66,np.minimum(ma,mb),mb));hv8=cv2.cvtColor(img,cv2.COLOR_RGB2HSV);skf=cv2.erode((fg&~HB&~(hair>0)&(hv8[...,0]<22)&(hv8[...,1]>50)&(lum>120)).astype(np.uint8),np.ones((5,5))).astype(np.float32);skf[:,620:]=0;onskin=(sm2_.__class__ is not None)&(cv2.remap(skf,FX(P[...,0]).astype(np.float32),RY(P[...,2]).astype(np.float32),cv2.INTER_LINEAR)>.5)&(azd<46)&HP.get('open_brow',True);al=np.where(((P[...,1]>hc[1]-.005)|(P[...,2]>hc[2]+.075))&~onskin,1.,np.where(onskin,0.,al));EA=V1[(np.abs(V0[:,0])>.0725)&(V0[:,2]>1.585)&(V0[:,2]<1.665)&(-V0[:,1]<.08)];EA=np.concatenate(EARP) if EARP else EA;ed_=cKDTree(EA).query(P[::4,::4].reshape(-1,3))[0].reshape(P[::4,::4].shape[:2]);ed_=cv2.resize(ed_.astype(np.float32),(TW,TH));ao_=cv2.morphologyEx((al>.5).astype(np.uint8),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(61,61)));al=np.where((azd>28)&(azd<72)&(ao_==0),0.,al);al=np.where((ed_<HP.get('ear_cut',.004 if EARP else .011))&(P[...,2]<EA[:,2].max()-.004),0.,al);al=np.where((np.linspace(0,1,TH)[:,None]>.965)&(P[...,1]<hc[1]),0.,al);n9,l9,s9,_=cv2.connectedComponentsWithStats((al>.5).astype(np.uint8));al=np.where((l9>0)&(s9[l9,4]<TH*TW*.02),0.,al);bk9=np.clip((azd-112)/22,0,1)*np.clip((hc[2]+.01-P[...,2])/.02,0,1)*(1. if HP.get('nape',True) else 0.);al=al*(1-bk9)+sm2_(BX(P[...,0]),RY(P[...,2]))*bk9;nh,lh,sh_9,_=cv2.connectedComponentsWithStats((al<=.5).astype(np.uint8));al=np.where((lh>0)&(sh_9[lh,4]<TH*TW*HP.get('hole',.004)),1.,al);pw9=60;al=np.hstack([al[:,-pw9:],al,al[:,:pw9]]).astype(np.float32);al=cv2.GaussianBlur(al,(0,0),HP.get('cut_soft',7.) if HP.get('soft_cut',RC.get('sex')=='f') else 1.5)[:,pw9:-pw9];al=np.clip((al-.5)*(4. if HP.get('soft_cut',RC.get('sex')=='f') else 1.)+.5,0,1);T8=np.dstack([T8,np.clip((al-.5)*4*127+127,0,255).astype(np.uint8)])
    b8_=T8[...,:3].astype(int);hr_=np.median((b8_[...,0]/np.maximum(b8_[...,2],1))[b8_[...,2]>60]);ml_=np.median(b8_.mean(2)[b8_[...,2]>25]);sk_=((b8_[...,2]>62)&(b8_[...,0]<b8_[...,2]*hr_*.72))|((b8_.mean(2)>ml_*1.75)&(b8_[...,2]-b8_[...,0]>34)&(b8_[...,0]<b8_[...,2]*hr_*.90))   # 머리색보다 누런 자리 = 살이 섞인 자리
    sk_=cv2.morphologyEx(sk_.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)))>0
    SF9=T8.shape[2]==4 and HP.get('soft_cut',RC.get('sex')=='f')
    if SF9 and HP.get('clean_edge',True):   # 이마 선: 원화에서 살인 곳은 잘라 내고, 남은 자리에 밴 살빛은 둘레 머리색으로 물들인다(최근접 색 조각이 생기지 않게 부드럽게)
        pw=90;wr=lambda x:np.concatenate([x[:,-pw:],x,x[:,:pw]],1);q9=wr(T8).astype(np.float32);R9=q9[...,:3];A9=q9[...,3]/255.
        sm9=cv2.GaussianBlur(R9,(0,0),2);rb9=sm9[...,0]/np.maximum(sm9[...,2],1);lm9=R9.mean(-1)
        red=(((rb9<hr_*.86)&(sm9[...,2]>50))|wr(sk_[...,None])[...,0]);red=cv2.morphologyEx(red.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)))
        nr=cv2.dilate((A9<.5).astype(np.uint8),np.ones((3,3)));lim=cv2.dilate(nr,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*HP.get('edge_eat',26)+1,)*2));g9=nr&red
        for _ in range(60): g9=cv2.dilate(g9,np.ones((3,3),np.uint8))&red&lim
        A9=np.where(g9>0,0.,A9);A9=cv2.GaussianBlur(A9.astype(np.float32),(0,0),5);A9=np.clip((A9-.5)*4+.5,0,1)
        rd=cv2.dilate(red,np.ones((11,11)));edg=cv2.dilate((A9<.5).astype(np.uint8),np.ones((9,9)));src=((rd==0)&(edg==0)&(wr(T8)[...,3]>127)).astype(np.float32);num=np.zeros_like(R9);den=np.zeros_like(lm9);
        for sg,wg in((7,1.),(18,.02),(50,.0004)): num+=wg*cv2.GaussianBlur(R9*src[...,None],(0,0),sg);den+=wg*cv2.GaussianBlur(src,(0,0),sg)
        bs=num/np.maximum(den,1e-9)[...,None];dt=np.clip(lm9/np.maximum(cv2.GaussianBlur(lm9,(0,0),7),1),.75,1.2)[...,None];k9_=cv2.GaussianBlur(np.maximum(rd,edg).astype(np.float32),(0,0),2.5)[...,None]
        R9=R9*(1-k9_)+bs*dt*k9_;T8=np.dstack([R9,A9*255])[:,pw:-pw].clip(0,255).astype(np.uint8);print('이마 선 정리: 잘라 냄 %.2f%%, 물들임 %.1f%%'%(100*(g9>0).mean(),100*k9_.mean()))
    else:
        if sk_.any() and sk_.mean()<.4:
            from scipy.ndimage import distance_transform_edt as ed5
            sk_=cv2.dilate(sk_.astype(np.uint8),np.ones((9,9)))>0;i5=ed5(sk_,return_distances=False,return_indices=True);T8=T8.copy();T8[...,:3]=np.where(sk_[...,None],T8[...,:3][i5[0],i5[1]],T8[...,:3]);print('머리카락 속 살색 지움 %.1f%%'%(sk_.mean()*100))
        if T8.shape[2]==4 and HP.get('soft_cut',RC.get('sex')=='f'):   # 오려낸 선 바로 안쪽은 살색이 섞여 있다: 조금 더 안쪽의 머리색을 끌어다 쓴다
            from scipy.ndimage import distance_transform_edt as ed6
            pw=80;A6=np.hstack([T8[:,-pw:,3],T8[...,3],T8[:,:pw,3]])>127;d6=ed6(A6);i6=ed6(d6<HP.get('edge_in',8),return_distances=False,return_indices=True);C6=np.hstack([T8[:,-pw:,:3],T8[...,:3],T8[:,:pw,:3]]);k6=np.clip((HP.get('edge_in',8)-d6)/6,0,1)[...,None];C6=C6*(1-k6)+cv2.GaussianBlur(C6[i6[0],i6[1]],(0,0),1.2)*k6;T8=np.dstack([C6[:,pw:-pw].clip(0,255).astype(np.uint8),T8[...,3]])
    cv2.imwrite(OUT+'hair.png',T8)
    lu=cv2.GaussianBlur(T_.mean(-1).astype(np.float32),(0,0),9 if not SC_ else 13);lu=lu-cv2.GaussianBlur(lu,(0,0),70);hh=lu[(np.linspace(0,TH-1,nt)).astype(int)][:,(np.arange(npn)*TW/npn).astype(int)];ed=np.clip(np.minimum(np.arange(nt)/3,(nt-1-np.arange(nt))/4),0,1)[:,None];Vh=Vh+n*((np.clip(hh*HP.get('relief',.00022 if RC.get('sex')=='f' else .00042),-.007,.008) if SC_ or not (RC['parts'].get('hair',{}).get('locks')=='auto' and RC['parts']['hair'].get('chunks',True)) else np.clip(hh*.00012,-.002,.002))*ed).reshape(-1,1);n=vnorm(Vh,Fhh)
    if SC_:   # 삐친 끝까지: 앞·옆에서 본 바깥 윤곽을 원화 윤곽에 붙인다
        NA=720;agf=np.linspace(-np.pi,np.pi,NA,endpoint=False);tr_=np.arange(30,380.)
        def out_(mask,cx,cz):
            R=[]
            for a_ in agf: X=(cx+np.sin(a_)*tr_).astype(int).clip(0,W_-1);Y=(cz-np.cos(a_)*tr_).astype(int).clip(0,H_-1);q=np.where(mask[Y,X])[0];R.append(tr_[q[-1]] if len(q) else 0)
            return gaussian_filter1d(np.array(R),.8,mode='wrap')*1.5*S
        M1=HB.copy();M1[:,620:]=False;M2=HB.copy();M2[:,:620]=False;M2[:,1420:]=False;M1f,M2f=M1,M2
        if HP.get('tips',True): op_=lambda m,r_=HP.get('tip_r',15):cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r_+1,2*r_+1)))>0;M1,M2=op_(M1),op_(M2)   # 덩어리는 매끈하게, 뾰족한 끝은 아래에서 진짜 가닥으로
        tf,ts=out_(M1,FX(0),RY(hc[2])),out_(M2,SX(-hc[1]),RY(hc[2]))
        for it in range(4):
            for T__,ui,sg_,lim in ((tf,0,1,1.52),(ts,1,-1,2.6)):
                q=Vh-hc;u=q[:,ui]*sg_;an=np.arctan2(u,q[:,2]);rr=np.hypot(u,q[:,2]);b=((an+np.pi)/(2*np.pi)*90).astype(int)%90;M_=np.zeros(90);np.maximum.at(M_,b,rr);ok=M_>0;ca=(np.arange(90)+.5)/90*2*np.pi-np.pi;Mr=np.interp(an,ca[ok],M_[ok],period=2*np.pi);Tt=np.interp(an,agf,T__,period=2*np.pi);ratio=np.where((Tt>.065)&(np.abs(an)<lim),np.clip(Tt/Mr,.82,1.30),1.);w_=np.clip((rr/Mr-.86)/.13,0,1)**1.5;edge_=np.clip((nt-1-np.repeat(np.arange(nt),npn))/5,0,1);f_=1+(ratio-1)*w_*edge_*.8;Vh[:,ui]=hc[ui]+q[:,ui]*f_;Vh[:,2]=hc[2]+q[:,2]*f_
        Vh=gaussian_filter1d(gaussian_filter1d(Vh.reshape(nt,npn,3),.55,axis=1,mode='wrap'),.45,axis=0,mode='nearest').reshape(-1,3)
        q=Vh-hc;rr=np.linalg.norm(q,axis=1);d_=q/rr[:,None];tp=np.repeat(np.arange(nt)/(nt-1),npn);mn=np.array([skin(v) for v in d_])+.007*np.clip((1-tp)/.05,.25,1);Vh=hc+d_*np.maximum(rr,mn)[:,None]   # 두피가 뚫고 나오지 않게
        if HP.get('round',True):   # 45도에서 눌려 보이지 않게: 층마다 타원보다 꺼진 모서리를 채운다
            zl9=np.linspace(Vh[:,2].min(),Vh[:,2].max(),26);ab=[]
            for z9_ in zl9:
                q9=np.abs(Vh[:,2]-z9_)<.011;x9=Vh[q9]
                ab.append([np.percentile(np.abs(x9[:,0]),96),(np.percentile(x9[:,1],3)+np.percentile(x9[:,1],97))/2,np.ptp(np.percentile(x9[:,1],[3,97]))/2] if q9.sum()>8 else [.03,hc[1],.03])
            ab=gaussian_filter1d(np.array(ab),1.0,axis=0,mode='nearest');a9,y9,b9=(np.interp(Vh[:,2],zl9,ab[:,c_]) for c_ in range(3));r9=np.hypot(Vh[:,0]/a9,(Vh[:,1]-y9)/b9);tg9=HP.get('round_to',.96);f9=np.clip(tg9/np.maximum(r9,.3),1,1.14);f9=1+(f9-1)*np.clip((Vh[:,2]-hc[2]-.01)/.03,0,1)*np.clip((Vh[:,2].max()-Vh[:,2])/.03,0,1);wf9=np.maximum(np.clip((Vh[:,1]-hc[1]+.02)/.05,0,1),np.clip((Vh[:,2]-hc[2]-.085)/.03,0,1));f9=1+(f9-1)*wf9;f9=gaussian_filter1d(gaussian_filter1d(f9.reshape(nt,npn),1.6,axis=1,mode='wrap'),1.2,axis=0,mode='nearest').reshape(-1);Vh=Vh.copy();Vh[:,0]*=f9;Vh[:,1]=y9+(Vh[:,1]-y9)*f9;print('머리 둥글게: 최대 %.0f%%'%((f9.max()-1)*100))
        er_=[]
        for T__,ui,sg_ in ((tf,0,1),(ts,1,-1)):
            q=Vh-hc;an=np.arctan2(q[:,ui]*sg_,q[:,2]);rr=np.hypot(q[:,ui],q[:,2]);b=((an+np.pi)/(2*np.pi)*90).astype(int)%90;M_=np.zeros(90);np.maximum.at(M_,b,rr);ca=(np.arange(90)+.5)/90*2*np.pi-np.pi;Tt=np.interp(ca,agf,T__);k_=(np.abs(ca)<1.5)&(Tt>.065);er_.append(np.abs(M_-Tt)[k_].mean()*1000)
        print('헤어 윤곽 오차 정면 %.1fmm 옆 %.1fmm'%tuple(er_));n=vnorm(Vh,Fhh)
    if EARP and EARC and HP.get('ear_tuck',True):   # 귀 둘레 머리카락은 머리에 붙는다: 귀 위로 들린 조각이 귀를 가리거나 구멍처럼 보이지 않게
        for sg9,(c11,_x) in EARC.items():
            EV=next((e for e in EARP if e[:,0].mean()*sg9>0),None)
            if EV is None: continue
            sd9=(Vh[:,0]*sg9>.03);dy9=cKDTree(EV[:,1:]).query(Vh[:,1:])[0];y9,z9_=Vh[:,1],Vh[:,2];bs=np.c_[np.ones(len(y9)),y9,z9_-1.62,y9*y9,(z9_-1.62)**2,y9*(z9_-1.62)]@c11;lim9=bs+.006+np.maximum(dy9-.003,0)*1.1;k9_=sd9&(dy9<.045);Vh[k9_,0]=sg9*np.minimum(np.abs(Vh[k9_,0]),np.maximum(lim9[k9_],.03))
        n=vnorm(Vh,Fhh)
        if ((Vh-hc)*n).sum()<0: n=-n
    uv=np.stack([np.tile(np.arange(npn)/npn,nt),np.repeat(np.arange(nt)/(nt-1),npn)],1)
    V2=np.concatenate([Vh.reshape(nt,npn,3),Vh.reshape(nt,npn,3)[:,:1]],1).reshape(-1,3);N2=np.concatenate([n.reshape(nt,npn,3),n.reshape(nt,npn,3)[:,:1]],1).reshape(-1,3);U2=np.stack([np.tile(np.arange(npn+1)/npn,nt),np.repeat(np.arange(nt)/(nt-1),npn+1)],1);F2=grid(nt,npn+1);U2[:,1]=np.clip(U2[:,1],.004,.994)
    f=np.cross(V2[F2[:,1]]-V2[F2[:,0]],V2[F2[:,2]]-V2[F2[:,0]])
    if (f*N2[F2[:,0]]).sum()<0:F2=F2[:,::-1]
    add('hair',V2*KX,F2,HW,U2,N2)
    if SC_ and HP.get('tips',True):   # 삐친 머리끝: 원화 윤곽에서 뾰족한 끝을 찾아 끝이 살아 있는 가닥을 붙인다
        PX=1.5*S;tips=[];topz=Vh[:,2].max();arttop=(hc[2]+(RY(hc[2])-np.where(M1f[:,int(FX(0))-260:int(FX(0))+260].any(1))[0][0])*PX)   # 원화 머리 꼭대기 높이: 키 맞춤 기준(가닥이 바뀌어도 몸 크기가 안 흔들리게)
        for view,M_0,M_1,cx in (('f',M1f,M1,FX(0)),('s',M2f,M2,SX(-hc[1]))):
            q=(M_0&~M_1).astype(np.uint8);nn_,ll_,ss_,_c=cv2.connectedComponentsWithStats(q);dt=cv2.distanceTransform((~M_1).astype(np.uint8),cv2.DIST_L2,3);dm=cv2.distanceTransform(M_1.astype(np.uint8),cv2.DIST_L2,3)
            for i in range(1,nn_):
                ys,xs=np.where(ll_==i)
                if len(ys)<40: continue
                j=dt[ys,xs].argmax();ln=dt[ys[j],xs[j]]
                if ln<HP.get('tip_min',15): continue
                ty,tx=ys[j],xs[j];yy9,xx9=np.mgrid[max(ty-9,0):ty+10,max(tx-9,0):tx+10];
                if (~fg[yy9.clip(0,H_-1),xx9.clip(0,W_-1)]).mean()<.35: continue   # 얼굴 위 가닥은 그림이 맡는다. 바깥으로 삐친 것만
                tip=np.array([xs[j],ys[j]],float);zt=hc[2]-(ys[j]-RY(hc[2]))*PX;fw=(xs[j]-cx)*PX
                if (view=='f' and zt<hc[2]+.055) or (view=='s' and fw>.06 and zt<hc[2]+.10): continue   # 귀밑머리·이마 앞은 그림이 맡는다
                ba=dt[ys,xs]<3
                if not ba.any(): continue
                root=np.array([xs[ba].mean(),ys[ba].mean()]);wd=max(np.hypot(np.ptp(xs[ba]),np.ptp(ys[ba])),8)*.5;mid=dt[ys,xs]>ln*.45;mid=np.array([xs[mid&(dt[ys,xs]<ln*.6)].mean(),ys[mid&(dt[ys,xs]<ln*.6)].mean()]) if (mid&(dt[ys,xs]<ln*.6)).any() else (root+tip)/2
                inn=root+(root-mid)/max(np.linalg.norm(root-mid),1)*min(28,ln*1.2);tips.append((view,cx,[inn,root,mid,tip],wd,ln))
        kt=0
        if HP.get('tip_shape',True):   # 삐친 끝을 원화 모양 그대로 떠서 가운데가 도톰한 조각으로 세운다(원뿔 가시 대신)
            from scipy.spatial import Delaunay
            tips=[]
            for view,M_0,M_1,cx in (('f',M1f,M1,FX(0)),('s',M2f,M2,SX(-hc[1]))):
                q=(M_0&~M_1).astype(np.uint8);nn_,ll_,ss_,_c=cv2.connectedComponentsWithStats(q);dt=cv2.distanceTransform((~M_1).astype(np.uint8),cv2.DIST_L2,3)
                for i in range(1,nn_):
                    m0=ll_==i;ys,xs=np.where(m0)
                    if len(ys)<HP.get('tip_area',90): continue
                    ln=dt[ys,xs].max();j=dt[ys,xs].argmax();zt=hc[2]-(ys[j]-RY(hc[2]))*PX;fw=(xs[j]-cx)*PX;yy9,xx9=np.mgrid[max(ys[j]-9,0):ys[j]+10,max(xs[j]-9,0):xs[j]+10]
                    if ln<HP.get('tip_len',9) or (~fg[yy9.clip(0,H_-1),xx9.clip(0,W_-1)]).mean()<.35: continue
                    if (view=='f' and zt<hc[2]+.02) or (view=='s' and (fw>.06 and zt<hc[2]+.10 or zt<hc[2]-.02)): continue
                    R0=int(HP.get('tip_in',20));x0,x1,y0,y1=xs.min()-R0-4,xs.max()+R0+5,ys.min()-R0-4,ys.max()+R0+5;x0,y0=max(x0,0),max(y0,0);sub=m0[y0:y1,x0:x1];body=cv2.dilate(sub.astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*R0+1,2*R0+1)))&M_0[y0:y1,x0:x1].astype(np.uint8);k_=4;big=cv2.GaussianBlur(cv2.resize(body*255,None,fx=k_,fy=k_,interpolation=cv2.INTER_CUBIC),(0,0),3.);ct,_h=cv2.findContours((big>127).astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE)
                    if not ct: continue
                    c_=max(ct,key=cv2.contourArea)[:,0].astype(float)/k_;per_=np.r_[0,np.cumsum(np.hypot(*np.diff(np.vstack([c_,c_[:1]]),axis=0).T))];st=7. if LITE else 3.;nb=max(8,int(per_[-1]/st));t_=np.linspace(0,per_[-1],nb,endpoint=False);cc_=np.vstack([c_,c_[:1]]);bd=np.stack([np.interp(t_,per_,cc_[:,0]),np.interp(t_,per_,cc_[:,1])],1)
                    d9=cv2.distanceTransform((big>127).astype(np.uint8),cv2.DIST_L2,5)/k_;at=lambda P:d9[(P[:,1]*k_).astype(int).clip(0,d9.shape[0]-1),(P[:,0]*k_).astype(int).clip(0,d9.shape[1]-1)];gs=8. if LITE else 4.;gx,gy=np.meshgrid(np.arange(0,body.shape[1],gs),np.arange(0,body.shape[0],gs));G2=np.stack([gx.ravel(),gy.ravel()],1);G2=G2[at(G2)>gs*.6]
                    P2=np.vstack([bd,G2]);tr=Delaunay(P2).simplices;cen=P2[tr].mean(1);tr=tr[at(cen)>.3]
                    if len(tr)<6: continue
                    Tm=HP.get('tip_thick',13.);dd=at(P2);dd[:nb]=0;h9=Tm*np.sqrt(np.clip(1-(1-np.clip(dd/Tm,0,1))**2,0,1))*.8*PX;px=P2[:,0]+x0;py=P2[:,1]+y0;hh_=(px-cx)*PX;zz=hc[2]-(py-RY(hc[2]))*PX;rt=(dt[y0:y1,x0:x1]<2)&(body>0);ry_,rx_=np.where(rt) if rt.any() else (ys-y0,xs-x0);rh=(rx_.mean()+x0-cx)*PX;rz=hc[2]-(ry_.mean()+y0-RY(hc[2]))*PX
                    if view=='f': near=np.argsort(np.hypot(Vh[:,0]-rh,Vh[:,2]-rz))[:12];yc_=float(Vh[near,1].mean());Fv=np.stack([hh_,yc_-h9,zz],1);Bv=np.stack([hh_,yc_+h9,zz],1)
                    else: Fv=np.stack([h9,hc[1]-hh_,zz],1);Bv=np.stack([-h9,hc[1]-hh_,zz],1)
                    ni=len(P2)-nb;mp=np.r_[np.arange(nb),len(P2)+np.arange(ni)];Vt=np.vstack([Fv,Bv[nb:]]);f=np.vstack([tr,mp[tr][:,::-1]]);f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2])];nt_=vnorm(Vt,f);ax_=1 if view=='f' else 0;sg_=-1 if view=='f' else 1
                    if nt_[nb:len(P2),ax_].mean()*sg_<0: f=f[:,::-1];nt_=-nt_
                    u_=np.stack([px/W_,py/H_],1);u_=np.vstack([u_,u_[nb:]]);add('brow',Vt*KX,f,HW,u_,nt_);kt+=1;topz=max(topz,Vt[:,2].max())
        for view,cx,P4,wd,ln in tips:
            C3=[]
            for p2 in P4:
                h_=(p2[0]-cx)*PX;zz=hc[2]-(p2[1]-RY(hc[2]))*PX;C3.append([h_,0.,zz] if view=='f' else [0.,hc[1]-h_,zz])
            C3=np.array(C3)
            for lay in (0.,):   # 깊이를 달리해 여러 겹
                if np.linalg.norm(C3[3]-hc)-np.linalg.norm(Vh[np.argsort(-(nz(Vh-hc)@nz(C3[3]-hc)))[:6]]-hc,axis=1).max()<HP.get('tip_out',.026): continue
                P3=C3.copy();kk_=1-abs(lay)*9
                if view=='f': P3[:,1]=Vh[np.linalg.norm((Vh-np.array([C3[1][0],0,C3[1][2]]))*[1,0,1],axis=1).argmin(),1]+lay
                else: P3[:,0]=lay
                vd=nz(P3[1]-hc);cs_=nz(Vh-hc)@vd;rs9=np.median(np.linalg.norm(Vh[np.argsort(-cs_)[:5]]-hc,axis=1));sh9=hc+vd*(rs9-.006)-P3[1]   # 뿌리를 머리 겉면 바로 밑에 박는다
                e9=P3[3].copy();P3[1]+=sh9;P3[0]=P3[1]-vd*.012+(P3[0]-C3[0]*0-P3[0])*0;P3[0]=P3[1]+nz(P3[1]-P3[3])*.022-vd*.008;P3[2]=(P3[1]+P3[3])/2+(P3[2]-(P3[1]-sh9+P3[3])/2);P3[2:]=P3[1]+(P3[2:]-P3[1])*kk_;NR=5 if LITE else 9;t=np.linspace(0,1,NR)
                from scipy.interpolate import CubicSpline as CS
                pp=CS([0,.34,.67,1.],P3)(t);T=nz(np.gradient(pp,axis=0));O=np.tile([0.,-1.,0.] if view=='f' else [1.,0.,0.],(NR,1));X=nz(np.cross(T,O));w0=wd*PX*kk_*np.interp(t,[0,.34,.6,.85,1],[1.05,1.,.72,.34,.01])
                an=np.linspace(0,2*np.pi,5 if LITE else 8,endpoint=False);g_=pp[:,None]+w0[:,None,None]*(np.cos(an)[None,:,None]*X[:,None]+np.sin(an)[None,:,None]*O[:,None]*.75);Vt=g_.reshape(-1,3);f=grid(NR,len(an),True);nt_=vnorm(Vt,f);cc=np.repeat(pp,len(an),0)
                if ((Vt-cc)*nt_).sum()<0: f=f[:,::-1];nt_=-nt_
                d=nz(P3[1]-hc);ur=(np.arctan2(d[0],-d[1])/(2*np.pi))%1;vr=.30;uu=np.clip(ur+np.tile(np.cos(an),NR)*.012,.003,.997);vv=vr+np.repeat(t,len(an))*.10
                add('hair',Vt*KX,f,HW,np.stack([uu,vv],1),nt_,col=np.repeat(np.repeat(np.interp(t,[0,.4,1],[.8,1.,1.1]),len(an))[:,None],3,1));kt+=1;topz=max(topz,Vt[:,2].max())
        open(OUT+'hairtop.txt','w').write('%.5f'%(arttop-topz));print('머리 꼭대기 원화와 차이 %.1fmm'%((arttop-topz)*1000))
        print('머리끝 가닥 %d곳 %d개'%(len(tips),kt))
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
    if os.environ.get('NOLOCK'): return V1
    k=0
    if SC_: return V1
    if RC['parts'].get('hair',{}).get('locks',True)=='auto':
        if RC['parts']['hair'].get('chunks',True):   # 굵은 가닥을 기와처럼 겹쳐 얹는다. 색은 겉면에 구운 원화 그림을 그대로 쓴다
            rg_=np.random.default_rng(RC['parts']['hair'].get('seed',5));lowa=lambda a_:np.interp(abs((np.degrees(a_)+180)%360-180),np.degrees(hx),np.degrees(hz));sw=RC['parts']['hair'].get('sweep',-1);amp=RC['parts']['hair'].get('chunk',1.75)
            GR=np.linalg.norm(Vh.reshape(nt,npn,3)-hc,axis=-1)
            def surf(a_,p_,h_):   # 이미 만든 겉면 위를 따라간다(머리 선 밖은 살갗 위)
                v=np.array([np.sin(p_)*np.sin(a_),-np.sin(p_)*np.cos(a_),np.cos(p_)]);t_=abs(p_)/np.radians(lowa(a_));r_=map_coordinates(GR,[[min(t_,.9)*(nt-1)],[(a_%(2*np.pi))/(2*np.pi)*npn]],order=1,mode='grid-wrap')[0];return hc+v*((r_ if t_<.9 else r_*max(0,1-(t_-.9)*.5)+0*skin(v))+h_)
            def chunk(path,w0,thick=.24):
                from scipy.interpolate import CubicSpline as CS
                NR=6 if LITE else 12;t=np.linspace(0,1,NR);path=np.array(path,float);q=CS(np.linspace(0,1,len(path)),path)(t);p=np.array([surf(np.radians(a_),np.radians(p_),h_) for a_,p_,h_ in q]);T=nz(np.gradient(p,axis=0));O=nz(p-hc);X=nz(np.cross(T,O));O=np.cross(X,T);wd=w0*np.interp(t,[0,.2,.5,.8,1],[.62,1,.94,.50,.01])
                prof=np.array([[-1,-.35],[-.55,.62],[0,1.0],[.55,.62],[1,-.35]]) if LITE else np.array([[-1,-.35],[-.72,.35],[-.38,.80],[-.05,.95],[.02,.72],[.40,.80],[.75,.38],[1,-.35],[0,-.7]]);g=p[:,None]+wd[:,None,None]*(prof[None,:,:1]*X[:,None]+prof[None,:,1:]*thick*O[:,None]);V=g.reshape(-1,3);k=len(prof);f=grid(NR,k,True);n=vnorm(V,f);cc=np.repeat(p,k,0)
                if ((V-cc)*n).sum()<0:f=f[:,::-1];n=-n
                d=nz(V-hc);ua=np.arctan2(d[:,0],-d[:,1]);mid=np.radians(path[len(path)//2,0]);ua=mid+((ua-mid+np.pi)%(2*np.pi)-np.pi);base=np.floor(mid/(2*np.pi));uu=np.clip(ua/(2*np.pi)-base,.002,.998);vv=np.clip(np.arccos(np.clip(d[:,2],-1,1))/np.array([lowa(x_)*np.pi/180 for x_ in ua]),.01,.93)
                sh=np.repeat(np.interp(t,[0,.25,.7,1],[.82,.98,1.05,1.12]),k)*np.tile(np.interp(prof[:,1],[-.7,-.35,.4,1],[.50,.74,1.,1.06]),NR);add('hair',V*KX,f,HW,np.stack([uu,vv],1),n,col=np.repeat(sh[:,None],3,1))
            rows=((.13,5),(.34,8),(.55,11),(.74,13)) if not LITE else ((.18,5),(.42,7),(.68,9))
            for r_,(fr_,cnt) in enumerate(rows):
                for q_ in range(cnt):
                    a0=-180+360*(q_+.5*(r_%2)+rg_.uniform(-.14,.14))/cnt;L0=lowa(np.radians(a0));p0=L0*fr_;sd_=np.sign(a0) or 1;af_=abs(a0)
                    if af_<58: continue   # 앞머리는 아래에서 따로
                    if af_<140: da=sd_*rg_.uniform(30,44);dp=rg_.uniform(20,32);lift=.019 if r_<len(rows)-1 else .011   # 옆: 뒤로 길게 흐르고 끝이 들린다
                    else: da=-sd_*rg_.uniform(0,9)*(1 if af_>165 else -1);dp=rg_.uniform(42,56);lift=.012 if r_<2 else .006
                    h_=lift*amp*rg_.uniform(.8,1.25);p1=min(p0+dp,lowa(np.radians(a0+da))*1.03);wd_=np.clip(np.pi*.135*np.sin(np.radians(max(p0,34)))/cnt*1.35,.019,.034)*rg_.uniform(.9,1.12)
                    chunk([(a0-da*.45,max(p0-dp*.40,2),-.007),(a0+da*.05,p0+(p1-p0)*.20,.002),(a0+da*.55,p0+(p1-p0)*.66,.006),(a0+da,p1,h_)],wd_)
            # 앞머리: 가르마(이마 왼쪽 위)에서 크게 쓸어 넘긴 몇 가닥 + 이마로 떨어지는 한 가닥
            q=-sw
            for path,wd_,th_ in (([(150*q,14,-.006),(70*q,22,.006),(20*q,34,.012),(-38*q,47,.017)],.034,.34),([(120*q,20,-.006),(62*q,33,.005),(12*q,46,.012),(-22*q,60,.017)],.031,.36),([(178*q,20,-.006),(-120*q+360*(q>0)*0,16,.004),(-82*q,32,.008),(-72*q,54,.020)],.030,.26) if False else ([(-150*q,8,-.006),(-120*q,18,.004),(-84*q,36,.008),(-74*q,58,.021)],.029,.26),([(30*q,28,-.005),(2*q,42,.008),(-18*q,55,.014),(-16*q,69,.012)],.017,.5),([(-20*q,24,-.005),(-40*q,36,.006),(-58*q,48,.010),(-66*q,66,.018)],.026,.3),([(70*q,16,-.006),(66*q,32,.004),(70*q,50,.008),(84*q,68,.018)],.028,.26),([(40*q,24,-.006),(44*q,38,.005),(52*q,50,.008),(62*q,61,.012)],.024,.26)): chunk(path,wd_,th_)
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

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
    hs_=cv2.cvtColor(img,cv2.COLOR_RGB2HSV);sk=fg&(lum>135)&(hs_[...,0]<25)&~hair;e0=290+PAD;R=[]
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
        row=sk[r_,620:1420];x=np.where(row)[0]+620;x=x[(x>SX(-.09))&(x<SX(.07))]
        if len(x)>6: bk.append(x.min())
        h_=np.where(hb[r_,620:1420])[0]+620;h_=h_[(h_>(x.min() if len(x)>6 else 1e9)+30)&(h_<SX(.09))]
        if len(h_)>2: fr.append(h_.min())
    if os.environ.get('HDBG'): print('귀 줄',top,bot,'뒤',bk[::6],'앞',fr[::6],'기준 뒤',SX(-.055),SX(.0))
    if len(bk)<5: return None
    back=float(np.percentile(bk,15));front=float(np.median(fr)) if len(fr)>3 else back+(bot-top)*.62
    front=min(front,back+(bot-top)*.80);front=max(front,back+(bot-top)*.50);return top,bot,out_,ck,back,front
def face_hb():   # 머리 덩어리만(눈썹·수염 빼고)
    n_,l_,st_,_=cv2.connectedComponentsWithStats(cv2.morphologyEx(hair.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))));HB=np.isin(l_,[i for i in range(1,n_) if st_[i,4]>6000]);yy_,xx_=np.mgrid[:H_,:W_];HB&=~((xx_<620)&(yy_>PAD+345));HB&=~((xx_>SX(.045))&(xx_<1420)&(yy_>PAD+372));return cv2.morphologyEx(HB.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((7,7)))>0
def build(add,grid,vnorm,nz,B,cloth,KX,RC,OUT,LITE,simp):
    HW={'head':1.}
    PAL_['hair_dark']=(RC.get('palette') or {}).get('hair_dark',[62,40,32])
    V,F,W=B['body'];hm=np.array([w.get('head',0)+w.get('neck_01',0) for w in W])
    keep=(V[:,2]>1.475)&(np.abs(V[:,0])<.13);Fh=F[keep[F].all(1)];u=np.unique(Fh);mp=-np.ones(len(V),int);mp[u]=np.arange(len(u));V0=V[u];Fh=mp[Fh];Wh=[W[i] for i in u]
    if LITE:V0,Fh,Wh=simp(V0,Fh,Wh,1300)
    V1=warp(V0);EAR=find_ear() if RC['art'].get('face_sheet') else None
    if EAR:
        t9,b9,o9,c9,k9_,f9=EAR;zt,zb=1.515+(810-(t9-PAD)*1.5)*S,1.515+(810-(b9-PAD)*1.5)*S;D9=lambda x:.05+((x-130)*1.5-1325)*S;yb9,yf9=-D9(k9_),-D9(f9);xo=o9*1.5*S
        em=(np.abs(V0[:,0])>.0745)&(V0[:,2]>1.583)&(V0[:,2]<1.657)&(-V0[:,1]<.068)&(-V0[:,1]>.020);q=V1[em];lo_,hi_=q.min(0),q.max(0);ax_=np.abs(q[:,0]);x0_,x1_=np.percentile(ax_,4),ax_.max();fz=(zt-zb)/(hi_[2]-lo_[2]);fy=(yb9-yf9)/(hi_[1]-lo_[1]);fx=np.clip((xo-x0_)/(x1_-x0_),.5,2.);print('귀 맞춤: 높이 %.0f%% 앞뒤 %.0f%% 튀어나옴 %.0f%% 위아래 %+.0fmm 앞뒤 %+.0fmm'%(fz*100,fy*100,fx*100,((zt+zb)-(hi_[2]+lo_[2]))*500,((yb9+yf9)-(hi_[1]+lo_[1]))*500))
        if .5<fz<2 and .5<fy<2:
            tg=V1.copy();tg[:,2]=zb+(V1[:,2]-lo_[2])*fz;tg[:,1]=yf9+(V1[:,1]-lo_[1])*fy;tg[:,0]=np.sign(V1[:,0])*(x0_+(np.abs(V1[:,0])-x0_)*fx);dl_=tg-V1
            for sg9 in (1,-1):
                me=em&(V0[:,0]*sg9>0);dd,ii9=cKDTree(V0[me]).query(V0,k=6);w9=np.exp(-(dd/.012)**2)+1e-12;nb=(dl_[me][ii9]*w9[...,None]).sum(1)/w9.sum(1)[:,None];f9_=np.where(me,1.,np.clip(1-dd[:,0]/.020,0,1)**2*(V0[:,0]*sg9>0))[:,None];V1=np.where((V0[:,0]*sg9>0)[:,None],V1+np.where(me[:,None],dl_,nb)*f9_,V1)

    # 이음매가 벌어지지 않게 같은 자리끼리 법선 평균
    k=np.round(V0,5);_,inv=np.unique(k,axis=0,return_inverse=True);inv=inv.ravel();n=vnorm(V1,Fh);a=np.zeros((inv.max()+1,3));np.add.at(a,inv,n);N=nz(a[inv])
    if (N*(V1-[0,-.05,1.65])).sum()<0:Fh=Fh[:,::-1];N=-N
    uf=np.stack([FX(V1[:,0])/W_,RY(V1[:,2])/H_],1);us=np.stack([SX(-V1[:,1])/W_,RY(V1[:,2])/H_],1)
    us0=us.copy();ear=(np.abs(V0[:,0])>.0685)&(V0[:,2]>1.59)&(V0[:,2]<1.66)&(-V0[:,1]<.075);us[:,1]=np.where(ear,np.maximum(us[:,1],(428/1.5+PAD)/H_),us[:,1]);us[:,0]=np.where(ear,np.clip(us[:,0],(130+(1282+EAR_DX)/1.5)/W_,(130+(1385+EAR_DX)/1.5)/W_),us[:,0])
    if EAR: us=us0
    w=np.clip((np.abs(N[:,0])-.50)/.30,0,1); D=-V1[:,1]; w=np.maximum(w,np.clip((.115-D)/.03,0,1)); w=np.where((np.abs(V0[:,0])>.066)&(V0[:,2]>1.59)&(V0[:,2]<1.65)&(-V0[:,1]<.075),1,w); w[D>.165]*=.15
    col=np.stack([1-w,np.ones(len(w)),np.ones(len(w))],1)
    # 턱선: 귀 밑에서 턱 끝으로 이어지는 선 아래를 안으로 깎는다
    je=np.array([-.030,1.580]);jc=V1[np.argmin(np.where((np.abs(V1[:,0])<.01)&(V1[:,2]<1.545)&(V1[:,2]>1.50),V1[:,1],9))][[1,2]];jd=(jc-je)/np.linalg.norm(jc-je);rel_=V1[:,[1,2]]-je;tj=rel_@jd/np.linalg.norm(jc-je);hj_=rel_[:,1]-rel_[:,0]*jd[1]/jd[0]
    jw=np.clip((tj+.02)/.15,0,1)*np.clip((.90-tj)/.25,0,1)*np.exp(-((hj_+.020)/.014)**2)*(hj_<0);js=RC.get('face_shape',{}).get('jawline',1.);V1=V1+np.stack([-np.sign(V1[:,0])*np.minimum(np.abs(V1[:,0])*.16,.011)*jw*js,.007*jw*js,.004*jw*js],1)
    up_=np.clip((tj+.02)/.15,0,1)*np.clip((.95-tj)/.15,0,1)*np.exp(-((hj_-.006)/.008)**2);V1=V1+np.stack([np.sign(V1[:,0])*.0028*up_*js*(np.abs(V1[:,0])>.03),0*up_,0*up_],1);JAO=1-.0*js*np.clip((tj+.05)/.2,0,1)*np.clip((1.05-tj)/.1,0,1)*np.exp(-np.maximum(-hj_-.012,0)/.040)*np.clip((-hj_-.001)/.014,0,1)
    n=vnorm(V1,Fh);a=np.zeros((inv.max()+1,3));np.add.at(a,inv,n);N3=nz(a[inv]);N3*=np.sign((N3*N).sum(1)+1e-9)[:,None];N=N3
    FS=RC.get('face_shape',{});SHT0=bool(RC['art'].get('face_sheet'))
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
    add('face',reshape(V1)*KX,Fh,Wh,uf,N,uv2=us,col=np.stack([col[:,0],JAO,col[:,2]],1))
    # 눈알
    e,ef,_=B['eyes'];
    for s in (1,-1):
        m=e[:,0]*s>0;c=e[m].mean(0);Fe=ef[m[ef].all(1)];u=np.unique(Fe);mp=-np.ones(len(e),int);mp[u]=np.arange(len(u))
        ce=np.array([s*EYE_X*S,-(DX(EYE_SX)-.0195),Z(434)]);P0=(e[u]-c)*1.42+ce;n=nz(P0-ce);ff=mp[Fe]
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
    if RC['art'].get('face_sheet'):   # 이마에 드리운 앞머리 그림은 살빛으로(머리카락은 입체가 따로 있다)
        by=int(np.min(BROW[0][:,1])/1.5)+PAD;bi=int(np.max(BROW[1][:,1])/1.5)+PAD;yy_,xx_=np.mgrid[:H_,:W_];drk=cv2.dilate((lum<150).astype(np.uint8),np.ones((15,15)))>0
        zone=((np.abs(xx_-382)<128)|((xx_>1105+EAR_DX/2)&(xx_<1292)))&(yy_<by-2)&(yy_>by-135)
        hb0=face_hb();rw_=hb0[290+PAD-24:290+PAD-4];fx_=np.where(rw_[:,:620].mean(0)>.5)[0];XI=(np.abs(fx_-382).min()-1) if len(fx_) else 128;sx9=np.where(rw_[:,620:1420].mean(0)>.5)[0];XH=(sx9.max()+620+2) if len(sx9) else SX(.05);zone=(cv2.dilate(hb0.astype(np.uint8),np.ones((17,17)))>0)&(yy_<290+PAD-14)&(((xx_<620)&(np.abs(xx_-382)<XI))|((xx_>XH)&(xx_<1420)));drk=zone&((lum<165)|(cv2.dilate(hb0.astype(np.uint8),np.ones((11,11)))>0));keepb=np.zeros((H_,W_),np.uint8)
        n8,l8,s8,_=cv2.connectedComponentsWithStats(((lum<105)&~hb0&(yy_>by-14)&(yy_<290+PAD+40)).astype(np.uint8));keepb=cv2.dilate(np.isin(l8,[i for i in range(1,n8) if s8[i,4]>250]).astype(np.uint8),np.ones((7,7)))>0;zone&=~keepb;drk&=~keepb
        src=(zone&~drk&er)|(((np.abs(xx_-382)<40)|((xx_>1180)&(xx_<1262)))&(yy_>by-6)&(yy_<by+2)&~drk&er);ws_=cv2.GaussianBlur(src.astype(np.float32),(0,0),22)+1e-4;fl_=cv2.GaussianBlur(face.astype(np.float32)*src[...,None],(0,0),22)/ws_[...,None];md_=np.median(face[src],0) if src.sum()>200 else np.array([226,150,106.]);cf=np.clip(ws_/.10,0,1)[...,None];fl_=fl_*cf+md_*(1-cf)
        a_=cv2.GaussianBlur((zone&drk).astype(np.float32),(0,0),5)[...,None];face=np.clip(face*(1-a_)+fl_*a_,0,255).astype(np.uint8)
    if (RC.get('palette') or {}).get('hair_ramp'): yy_,xx_=np.mgrid[:H_,:W_];yy_=yy_-PAD;ok_=np.where(xx_<700,(yy_<277)|(np.abs(xx_-382)>122),(yy_<277)|(xx_<1115));hm_=cv2.GaussianBlur((hair&ok_).astype(np.float32),(0,0),1.5)[...,None];face=(face*(1-hm_)+ramp(face,RC)*hm_).astype(np.uint8)
    bd=float(RC['parts'].get('hair',{}).get('beard',0))   # 수염 자국~짧은 수염: 턱과 코 밑을 어둡게
    if bd>0:
        yy,xx=np.mgrid[:H_,:W_].astype(np.float32);yy=yy-PAD;fm=np.zeros((H_,W_),np.float32);rows=lambda y:np.clip((y-392)/40,0,1)
        u=np.abs(xx-382)/150;jaw=np.clip((yy-(372+70*np.clip(1-u,0,1)))/22,0,1)*np.clip((560-yy)/18,0,1)*(xx<700);mus=np.exp(-((yy-396)/13)**2)*np.clip(1.15-np.abs(xx-382)/72,0,1)*(xx<700);lip=np.exp(-((yy-421)/12)**4)*np.clip(1.2-np.abs(xx-382)/62,0,1)*(xx<700)
        sx_=(xx-1160)/130;js=np.clip((yy-(330+105*np.clip((xx-1085)/190,0,1)))/20,0,1)*np.clip((548-yy)/16,0,1)*np.clip((xx-1055)/16,0,1)*(xx>900);ls=np.exp(-((yy-421)/12)**4)*np.clip((xx-1228)/12,0,1);ms=np.exp(-((yy-396)/13)**2)*np.clip((xx-1222)/12,0,1)
        k=np.clip(np.maximum(jaw,mus)*(1-.9*lip)+np.maximum(js,ms)*(1-.9*ls),0,1);rg=np.random.default_rng(3).normal(size=(H_,W_)).astype(np.float32);rg=cv2.GaussianBlur(rg,(0,0),sigmaX=.9,sigmaY=2.6);rg/=rg.std();hcol=np.array(PAL_[ 'hair_dark'],np.float32);k=cv2.GaussianBlur(k.astype(np.float32),(0,0),3)*bd;face=np.clip(face*(1-k[...,None])+(hcol*(1+.22*rg[...,None]))*k[...,None],0,255).astype(np.uint8)
    cv2.imwrite(OUT+'brow.png',cv2.cvtColor(face,cv2.COLOR_RGB2BGR))
    if not SHT:
        bm_=np.zeros((H_,W_),np.uint8);up,lo=BROW;ys_=np.r_[up[:,1],lo[:,1]]/1.5+PAD;xs_=-np.r_[up[:,0],lo[:,0]]/1.5;y0_,y1_=int(ys_.min()-6),int(ys_.max()+5);x0_,x1_=int(xs_.min()-7),int(xs_.max()+7);bm_[y0_:y1_,382-x1_:382-x0_]=255;bm_[y0_:y1_,382+x0_:382+x1_]=255;bm_[y0_:y1_,int(SX(-np.interp(x1_*S*1.5,[0,1],[0,0])) if False else 1160+EAR_DX/3):1280]=255;bm_=cv2.bitwise_and(bm_,cv2.dilate(((lum<128)).astype(np.uint8)*255,np.ones((9,9))));face=cv2.inpaint(face,bm_,9,cv2.INPAINT_TELEA);sm_=cv2.GaussianBlur(face,(0,0),5);bk_=cv2.GaussianBlur((bm_>0).astype(np.float32),(0,0),3)[...,None];face=(face*(1-bk_)+sm_*bk_).astype(np.uint8)
    if SHT:   # 눈알용 그림: 원화 눈을 잘라 속눈썹 그늘까지 살린다
        ex_=EYE_BOX[1][0]-382;rad=int(ex_*.62);c_=ART_EYE[290+PAD-rad:290+PAD+rad,int(382+ex_)-rad:int(382+ex_)+rad];c2_=ART_EYE[290+PAD-rad:290+PAD+rad,int(382-ex_)-rad:int(382-ex_)+rad];up_=lambda q:cv2.resize(q,(512,512),interpolation=cv2.INTER_LANCZOS4);both=np.hstack([up_(c_),up_(c2_)]);b_=cv2.GaussianBlur(both,(0,0),2.2);both=np.clip(both.astype(float)*1.7-b_*.7,0,255);hs=both.max(2)-both.min(2);wh_=np.clip((70-hs)/40,0,1)*np.clip((both.mean(2)-110)/60,0,1);both=np.clip(both*(1+.16*wh_[...,None]),0,255);
        for o_ in (0,512):   # 눈동자 크기를 재고 바깥은 매끈한 흰자로
            e_=both[:,o_:o_+512].astype(float);l_=e_@[.3,.59,.11];row=l_[250:300].mean(0);sc_=np.percentile(e_[200:330].reshape(-1,3)[(e_[200:330].max(2)-e_[200:330].min(2)).ravel()<60],75,axis=0) if ((e_[200:330].max(2)-e_[200:330].min(2))<60).sum()>200 else np.array([235,226,220.]);thr=(row[236:276].mean()+sc_@[.3,.59,.11])/2;R0=256
            a0_=256;b0_=256
            while a0_>20 and row[a0_]<thr: a0_-=1
            while b0_<492 and row[b0_]<thr: b0_+=1
            ir_=np.clip((b0_-a0_)/2*1.06,72,150);cx_=(a0_+b0_)/2;yy9,xx9=np.mgrid[:512,:512];yb_=262
            while yb_<430 and l_[yb_,int(cx_)-14:int(cx_)+14].mean()<thr: yb_+=1
            ir_=min(ir_,150);cy_=yb_-ir_+2;d9=np.hypot(xx9-cx_,yy9-cy_)
            # 눈꺼풀에 가린 눈동자 위쪽은 아래쪽을 뒤집어 잇는다
            fl9=e_[np.clip((2*cy_-yy9),0,511).astype(int),xx9];top=np.clip((cy_-.45*ir_-yy9)/12,0,1)[...,None];iris=e_;m9=np.clip((ir_-d9)/5,0,1)[...,None];white=np.maximum(sc_,[222,214,210])*(1-.38*np.clip((cy_-.25*ir_-yy9)/130,0,1))[...,None]*(1-.14*np.clip((np.abs(xx9-256)-150)/100,0,1))[...,None];lim=1-.35*np.clip((d9-ir_*.84)/(ir_*.16),0,1)[...,None]
            lid=np.clip((cy_-.42*ir_-yy9)/(.30*ir_),0,1)[...,None]*np.clip((ir_*2.1-np.abs(xx9-cx_))/(ir_*.5),0,1)[...,None];both[:,o_:o_+512]=((iris*lim)*m9+white*(1-m9))*(1-lid)+e_*lid
        cv2.imwrite(OUT+'eye.png',cv2.cvtColor(np.clip(both,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR));EYE_ART=rad*1.5*S
    fu_=cv2.resize(face,None,fx=2,fy=2,interpolation=cv2.INTER_LANCZOS4);fb_=cv2.GaussianBlur(fu_,(0,0),2.4);cv2.imwrite(OUT+'face.png',cv2.cvtColor(np.clip(fu_.astype(float)*1.55-fb_*.55,0,255).astype(np.uint8),cv2.COLOR_RGB2BGR))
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
    X1=V1[np.array([w.get('head',0)>.5 for w in Wh])&~((np.abs(V0[:,0])>.0725)&(V0[:,2]>1.585)&(V0[:,2]<1.665)&(-V0[:,1]<.08))]-hc;Xn=nz(X1);Xl=np.linalg.norm(X1,axis=1)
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
    wa=np.clip(-Nn[...,1]-.25,0,1)**2;wb=np.clip(np.abs(Nn[...,0])*.95+np.clip(Nn[...,2],0,1)*.55-.1,0,1)**2;wc=np.clip(Nn[...,1]-.25,0,1)**2;wa,wb,wc=[w_9**HP.get('sharp',3.) for w_9 in (wa,wb,wc)];s_=wa+wb+wc+1e-9   # 세 그림이 겹쳐 흐려지지 않게 한쪽을 또렷이
    T_=(a*wa[...,None]+b*wb[...,None]+c*wc[...,None])/s_[...,None];T8=cv2.cvtColor(ramp(np.clip(T_,0,255).astype(np.uint8),RC),cv2.COLOR_RGB2BGR)
    if SC_:
        sh_=cv2.GaussianBlur(T8,(0,0),1.6);T8=np.clip(T8.astype(float)*1.7-sh_*.7,0,255).astype(np.uint8);HF=HB.astype(np.float32);sm2_=lambda x,y:cv2.remap(HF,x.astype(np.float32),y.astype(np.float32),cv2.INTER_LINEAR)
        ma,mb=sm2_(FX(P[...,0]),RY(P[...,2])),sm2_(SX(-P[...,1]),RY(P[...,2]));azd=np.degrees(np.arctan2(np.abs(P[...,0]),-(P[...,1]-hc[1])));al=np.where(azd<34,ma,np.where(azd<66,np.minimum(ma,mb),mb));al=np.where((P[...,1]>hc[1]-.005)|(P[...,2]>hc[2]+.075),1.,al);EA=V1[(np.abs(V0[:,0])>.0725)&(V0[:,2]>1.585)&(V0[:,2]<1.665)&(-V0[:,1]<.08)];ed_=cKDTree(EA).query(P[::4,::4].reshape(-1,3))[0].reshape(P[::4,::4].shape[:2]);ed_=cv2.resize(ed_.astype(np.float32),(TW,TH));ao_=cv2.morphologyEx((al>.5).astype(np.uint8),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(61,61)));al=np.where((azd>28)&(azd<72)&(ao_==0),0.,al);al=np.where((ed_<.011)&(P[...,2]<EA[:,2].max()-.004),0.,al);al=np.where((np.linspace(0,1,TH)[:,None]>.965)&(P[...,1]<hc[1]),0.,al);n9,l9,s9,_=cv2.connectedComponentsWithStats((al>.5).astype(np.uint8));al=np.where((l9>0)&(s9[l9,4]<TH*TW*.02),0.,al);al=cv2.GaussianBlur(al.astype(np.float32),(0,0),1.5);T8=np.dstack([T8,np.clip((al-.5)*4*127+127,0,255).astype(np.uint8)])
    cv2.imwrite(OUT+'hair.png',T8)
    lu=cv2.GaussianBlur(T_.mean(-1).astype(np.float32),(0,0),9 if not SC_ else 13);lu=lu-cv2.GaussianBlur(lu,(0,0),70);hh=lu[(np.linspace(0,TH-1,nt)).astype(int)][:,(np.arange(npn)*TW/npn).astype(int)];ed=np.clip(np.minimum(np.arange(nt)/3,(nt-1-np.arange(nt))/4),0,1)[:,None];Vh=Vh+n*((np.clip(hh*HP.get('relief',.00042),-.007,.008) if SC_ or not (RC['parts'].get('hair',{}).get('locks')=='auto' and RC['parts']['hair'].get('chunks',True)) else np.clip(hh*.00012,-.002,.002))*ed).reshape(-1,1);n=vnorm(Vh,Fhh)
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
        er_=[]
        for T__,ui,sg_ in ((tf,0,1),(ts,1,-1)):
            q=Vh-hc;an=np.arctan2(q[:,ui]*sg_,q[:,2]);rr=np.hypot(q[:,ui],q[:,2]);b=((an+np.pi)/(2*np.pi)*90).astype(int)%90;M_=np.zeros(90);np.maximum.at(M_,b,rr);ca=(np.arange(90)+.5)/90*2*np.pi-np.pi;Tt=np.interp(ca,agf,T__);k_=(np.abs(ca)<1.5)&(Tt>.065);er_.append(np.abs(M_-Tt)[k_].mean()*1000)
        print('헤어 윤곽 오차 정면 %.1fmm 옆 %.1fmm'%tuple(er_));n=vnorm(Vh,Fhh)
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
                if ln<7: continue
                ty,tx=ys[j],xs[j];yy9,xx9=np.mgrid[max(ty-9,0):ty+10,max(tx-9,0):tx+10];
                if (~fg[yy9.clip(0,H_-1),xx9.clip(0,W_-1)]).mean()<.35: continue   # 얼굴 위 가닥은 그림이 맡는다. 바깥으로 삐친 것만
                tip=np.array([xs[j],ys[j]],float);zt=hc[2]-(ys[j]-RY(hc[2]))*PX;fw=(xs[j]-cx)*PX
                if (view=='f' and zt<hc[2]+.012) or (view=='s' and fw>.06 and zt<hc[2]+.10): continue   # 귀밑머리·이마 앞은 그림이 맡는다
                ba=dt[ys,xs]<3
                if not ba.any(): continue
                root=np.array([xs[ba].mean(),ys[ba].mean()]);wd=max(np.hypot(np.ptp(xs[ba]),np.ptp(ys[ba])),8)*.5;mid=dt[ys,xs]>ln*.45;mid=np.array([xs[mid&(dt[ys,xs]<ln*.6)].mean(),ys[mid&(dt[ys,xs]<ln*.6)].mean()]) if (mid&(dt[ys,xs]<ln*.6)).any() else (root+tip)/2
                inn=root+(root-mid)/max(np.linalg.norm(root-mid),1)*min(28,ln*1.2);tips.append((view,cx,[inn,root,mid,tip],wd,ln))
        kt=0
        for view,cx,P4,wd,ln in tips:
            C3=[]
            for p2 in P4:
                h_=(p2[0]-cx)*PX;zz=hc[2]-(p2[1]-RY(hc[2]))*PX;C3.append([h_,0.,zz] if view=='f' else [0.,hc[1]-h_,zz])
            C3=np.array(C3)
            for lay in ((0.,) if LITE else (0.,.016,-.016)) if view=='f' else ((.012,-.012) if LITE else (.030,0.,-.030)):   # 깊이를 달리해 여러 겹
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

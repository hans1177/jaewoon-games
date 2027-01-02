# 원화 입히기: 완성한 모델을 원화와 같은 자세로 세워 겹치고, 어긋난 만큼 모양을 당긴 뒤, 원화 그림을 앞·옆·뒤에서 그대로 입힌다
# 쓰는 법: python3 maker/cast.py <설정.json> [--lite]   (make.py 다음에)
import numpy as np,json,sys,os,cv2
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sheets
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt as edt,gaussian_filter1d
REC=sys.argv[1];LITE='--lite' in sys.argv;RC=json.load(open(REC));OUT='sl/taw/%s%s/'%(RC['id'],'_lite' if LITE else '');info=json.load(open(OUT+'info.json'));PAL=info['pal'];C_={**RC.get('cast',{}),**json.loads(os.environ.get('CASTTRY','{}'))}
if not C_.get('on',True): sys.exit()
# ── 모델 모으기 ──
import shutil
if '@"' not in open(OUT+'armor.json').read(): shutil.copy(OUT+'armor.json',OUT+'armor_raw.json');shutil.copy(OUT+'joints.json',OUT+'joints_raw.json')   # 입히기 전 모습을 남겨 두고 몇 번이든 다시 시도한다
D=json.load(open(OUT+'armor_raw.json'));J={k:np.array(v) for k,v in json.load(open(OUT+'joints_raw.json')).items()};KEEP=('face','eye','brow','hair','lock','hand')   # 머리와 손은 전용 원화가 따로 있다
COL={'gold':(205,150,62),'steel':(138,131,146),'cuirass':(138,131,146),'blade':(138,131,146),'cloth':PAL['under'],'blue':PAL['cloth'],'tabard':PAL['cloth'],'cape':PAL['cape'],'plume':PAL['plume'],'leather':PAL['leather'],'leather2':PAL['leather'],'boot':PAL['leather'],'sole':[int(c*.8) for c in PAL['leather']],'face':PAL['skin'],'hand':PAL['skin'],'skin':PAL['skin'],'eye':(235,225,220),'brow':(50,32,28),'hair':PAL.get('hair_dark',(66,44,38)),'lock':(66,44,38)}
V=[];N=[];F=[];M=[];B=[];W=[];SL={};k=0
for m,q in D.items():
    v=np.array(q['v'],float).reshape(-1,3);SL[m]=slice(k,k+len(v));V.append(v);N.append(np.array(q['n'],float).reshape(-1,3));f=np.array(q['i'],int).reshape(-1,3)+k;F.append(f);M+=[m]*len(v);B.append(np.array(q['b']).reshape(-1,4));W.append(np.array(q['w'],float).reshape(-1,4));k+=len(v)
V=np.concatenate(V);N=np.concatenate(N);F=np.concatenate(F);B=np.concatenate(B);W=np.concatenate(W);M=np.array(M);BC=np.array([COL.get(m,(120,120,120)) for m in M],float);n_=len(V)
from scipy.ndimage import map_coordinates as mc_
def smp(a,x,y): return np.stack([mc_(a[...,i],[y,x],order=1,mode='nearest') for i in range(a.shape[2])],1)
FR=RC.get('frame',1.);head=np.isin(M,KEEP)
def wt(keys): return sum(np.where(np.isin(B[:,i],keys),W[:,i],0) for i in range(4))
NB=sorted(set(B.ravel()));ends=lambda s,ks:[b for b in NB if b.endswith('_'+s) and any(t in b for t in ks)]
FING=('hand','index','middle','ring','pinky','thumb');LOW=('lowerarm','forearm','elbow','wrist')+FING;ARM=('upperarm','shoulder_h')+LOW
wa={s:wt(ends(s,ARM)) for s in 'lr'};wl={s:wt(ends(s,LOW)) for s in 'lr'};wt_={s:wt(ends(s,('thigh','calf','knee','ankle','foot','ball'))) for s in 'lr'}
def rot(P,c,a):   # 정면 평면에서 돌리기
    x,y=P[:,0]-c[0],P[:,1]-c[1];o=P.copy();o[:,0]=c[0]+x*np.cos(a)-y*np.sin(a);o[:,1]=c[1]+x*np.sin(a)+y*np.cos(a);return o
def pose(P,p,inv=False):
    a1,a2,l1,e1=p[:4];P=P.copy()
    def bend(P,sg):
        for s in 'lr':
            c=J['lowerarm_'+s];a=sg*e1*np.clip(wl[s],0,1);y,z=P[:,1]-c[1],P[:,2]-c[2];P=P.copy();P[:,1]=c[1]+y*np.cos(a)-z*np.sin(a);P[:,2]=c[2]+y*np.sin(a)+z*np.cos(a)
        return P
    if not inv: P=bend(P,1)
    for s,g in(('l',1),('r',-1)):
        st=[(J['lowerarm_'+s],g*a2*np.clip(wl[s],0,1)),(J['upperarm_'+s],g*a1*np.clip(wa[s],0,1)),(J['thigh_'+s],g*l1*np.clip(wt_[s],0,1)*(M!='tabard'))]
        for c,a in (st if not inv else [(c,-a) for c,a in st[::-1]]): P=rot(P,c,a)
    return bend(P,-1) if inv else P
# ── 원화 ──
im=cv2.cvtColor(cv2.imread(RC['art']['body']),cv2.COLOR_BGR2RGB);FG,_=sheets.split(im);H,WW=im.shape[:2]
def plug(q):   # 배경과 색이 비슷한 강철이 구멍으로 뚫린 곳 메우기
    m=q[4].copy();n,l,st,_=cv2.connectedComponentsWithStats((~m).astype(np.uint8),connectivity=4)
    for i in range(1,n):
        if st[i,4]<m.sum()*.03: m[l==i]=True
    return (*q[:4],m)
FG=[plug(q) for q in FG];y0,y1=FG[0][1],FG[0][3]
def cen(m,y0,y1): r=m[int(y0+.36*(y1-y0)):int(y0+.44*(y1-y0))];x=np.where(r.sum(0)>r.shape[0]*.5)[0];return x
def torso(m): x=cen(m,y0,y1);mid=(m.any(0).nonzero()[0][[0,-1]]).mean();g=np.split(x,np.where(np.diff(x)>2)[0]+1);g=min(g,key=lambda q:abs((q[0]+q[-1])/2-mid));return (g[0]+g[-1])/2
cf,cb=torso(FG[0][4]),torso(FG[2][4])
def proj(P,view,c=None):   # → 그림 x, 그림 y, 깊이(클수록 앞)
    y=y1-(P[:,1]-YB)*SC
    if view=='f': return np.stack([cf+P[:,0]*FR*SC,y,P[:,2]],1)
    if view=='b': return np.stack([cb-P[:,0]*FR*SC,y,-P[:,2]],1)
    return np.stack([CS+P[:,2]*FR*SC,y,P[:,0]*(1 if view=='l' else -1)],1)
K=C_.get('res',1)
def raster(P,view,sub=None):   # 뒤에서 앞으로 칠해서 맨 앞 면 번호를 얻는다
    q=proj(P,view);f=F if sub is None else F[sub];o=np.argsort(q[f][:,:,2].mean(1));id_=np.zeros((H,WW,3),np.uint8);t=(q[f][:,:,:2]*16).round().astype(np.int32)
    src=np.arange(len(F)) if sub is None else np.where(sub)[0]
    for i in o: n=int(src[i])+1;cv2.fillConvexPoly(id_,t[i],(n&255,(n>>8)&255,n>>16),shift=4)
    a=id_.astype(np.int64);return a[...,0]+(a[...,1]<<8)+(a[...,2]<<16)-1,q
def sil(P,view,h=1.):   # h=.5 이면 반 크기로 빠르게
    q=proj(P,view)[:,:2]*h;z=np.zeros((int(H*h),int(WW*h)),np.uint8);t=(q[F]*8).round().astype(np.int32)
    for c in t: cv2.fillConvexPoly(z,c,1,shift=3)
    return z>0
half=lambda m:cv2.resize(m.astype(np.uint8),(WW//2,H//2),interpolation=cv2.INTER_NEAREST)>0
# ── 1. 자세 맞추기 ──
VR=V.copy();YB,YT=V[:,1].min(),V[:,1].max();HT_='sl/taw/%s/hairtop.txt'%RC['id'];YT=YT+float(np.clip(float(open(HT_).read()),-.05,.05)) if os.path.exists(HT_) else YT;SC=(y1-y0)/(YT-YB);CS=0
ms=FG[1][4];xs=np.where(ms.any(0))[0];tz=V[:,2];CS=(xs[0]+xs[-1])/2-(tz.max()+tz.min())/2*FR*SC
B2={v:half(m) for v,m in (('f',FG[0][4]),('r',FG[1][4]))}
hw=np.clip(wt(['head']),0,1)+np.clip(wt(['neck_01']),0,1)*np.clip((V[:,1]-J['neck_01'][1])/.05,0,1);hw=np.clip(np.where(np.isin(M,('hair','eye','brow','lock')),1,hw),0,1)
def headfit(P,q): c=np.array([0,J['neck_01'][1]+.02,J['neck_01'][2]]);return P+((P-c)*(q[4]-1)+np.array([0,q[6],q[5]]))*hw[:,None]
def iou(a,b): return (a&b).sum()/(a|b).sum()
d_=np.mean([(J['hand_'+s_]-J['lowerarm_'+s_])*[1,-1,1] for s_ in 'lr'],0);E0=float(np.clip(np.arctan2(d_[2],d_[1]),-.3,1.3))-.06
def full(q):
    global CS
    P=pose(headfit(V,q),q[:4]);CS=CS0+q[7];return iou(sil(P,'f',.5),B2['f'])*.5+iou(sil(P,'r',.5),B2['r'])*.5-C_.get('arm_keep',.02)*(q[3]-E0)**2   # 옆모습에서 팔은 몸에 가려 윤곽으로 안 잡힌다 → 곧게 늘어뜨린 쪽을 먼저
HI='sl/taw/%s/cast.npz'%RC['id'];CS0=CS
if LITE: HQ=np.load(HI,allow_pickle=True);ph=HQ['ph'];SC,YB,CS=HQ['sc']
p=np.array([-.1,-.1,0.,E0,1.,0.,0.,0.]);st=np.array([.14,.12,.04,.35,.08,.02,.02,14.]);RE=not LITE and os.environ.get('REPOSE')=='0' and os.path.exists(HI)
if RE: ph_=np.load(HI,allow_pickle=True)['ph'];p=ph_
best=full(p) if not LITE else 0
for it in range(5 if not (LITE or RE) else 0):   # 팔·다리 각도, 머리 크기·자리를 겹침이 늘어나는 쪽으로
    for i in range(8):
        for s in(1,-1):
            while True:
                q=p.copy();q[i]+=s*st[i];q[4]=np.clip(q[4],.8,1.15)
                if q[i]==p[i]: break
                c=full(q)
                if c>best+1e-5: best,p=c,q
                else: break
    st*=.5
if LITE: p=ph
else: full(p)
V=headfit(V,p);J['head']=J['head']+np.array([0,p[6],p[5]]);ph=p;p=p[:4];PQ=pose(V,p);best,s1=iou(sil(PQ,'f'),FG[0][4]),iou(sil(PQ,'r'),FG[1][4]);print('머리: 크기 %.2f 앞뒤 %+.0fmm 위아래 %+.0fmm'%(ph[4],ph[5]*1000,ph[6]*1000))
print('자세 맞춤: 팔 %.2f 팔꿈치 %.2f 다리 %.2f  겹침 정면 %.0f%% 옆 %.0f%%'%(*p[:3],best*100,s1*100))
if os.environ.get('DBG'):
    cv2.imwrite('dbg.png',np.hstack([np.dstack([sil(pose(V,p),v)*200,masks_*200,sil(pose(V,p),v)*0]).astype(np.uint8) for v,masks_ in (('f',FG[0][4]),('r',FG[1][4]))]))
# ── 2. 겹쳐서 당기기 ──
BGc=np.array([70,190,90]);masks={'f':FG[0][4],'b':FG[2][4],'r':FG[1][4],'l':FG[1][4]}
def artv(m): a=im.copy();a[~m]=BGc;return a
def paint(id_,P):
    nn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]);nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-12;return nn
def render(id_,view,nn):
    o=np.tile(BGc,(H,WW,1)).astype(float);ok=id_>=0;i=id_[ok];ax={'f':2,'b':2,'l':0,'r':0}[view];sh=.72+.34*np.abs(nn[i,ax])+.10*nn[i,1];o[ok]=BC[F[i,0]]*sh[:,None];return np.clip(o,0,255).astype(np.uint8)
DIS=cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM);DIS.setFinestScale(1);DIS.setPatchSize(12);DIS.setPatchStride(4);DIS.setVariationalRefinementAlpha(40.);DIS.setVariationalRefinementIterations(8)
def feat(a,m):   # 색을 견주기 좋게: 금빛·밝기·윤곽을 한 장에
    l=cv2.cvtColor(cv2.GaussianBlur(a,(0,0),1.2),cv2.COLOR_RGB2LAB).astype(float);e=np.clip(edt(m)*9,0,80);g=l[...,0]*.35+(l[...,2]-128)*1.7+60+e*.55;g[~m]=0;return np.clip(g,0,255).astype(np.uint8)
def flow(view,id_,nn):
    m1=id_>=0;m2=masks[view];a,b=feat(render(id_,view,nn),m1),feat(artv(m2),m2);fl=DIS.calc(a,b,None);return fl
def rim(m):   # 윤곽 점과 바깥 방향
    c,_=cv2.findContours(m.astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE);d=cv2.GaussianBlur((edt(m)-edt(~m)).astype(np.float32),(0,0),2.5);gx,gy=cv2.Sobel(d,cv2.CV_32F,1,0),cv2.Sobel(d,cv2.CV_32F,0,1);p_=np.concatenate([q[:,0] for q in c if len(q)>60]).astype(float);i=p_.astype(int);g=-np.stack([gx[i[:,1],i[:,0]],gy[i[:,1],i[:,0]]],1);return p_,g/(np.linalg.norm(g,axis=1)[:,None]+1e-6)
def snap(view,id_,q):   # 모델 테두리에 있는 점 → 원화 테두리까지 옮길 거리
    m1=id_>=0
    if view in 'rl': m1=cv2.morphologyEx(m1.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((5,5)))>0
    p1,g1=rim(m1);p2,g2=rim(masks[view]);kw=14.;_,i=cKDTree(np.c_[p2,g2*kw]).query(np.c_[p1,g1*kw]);dv=p2[i]-p1;ok=(np.hypot(*dv.T)<C_.get('snap',.045)*SC)&((g1*g2[i]).sum(1)>.6);dv=(dv*g1).sum(1)[:,None]*g1
    d,j=cKDTree(p1).query(q[:,:2]);return dv[j]*ok[j][:,None],(d<2.6)&ok[j]
lab=np.zeros(n_,int)
for i,s in enumerate('lr'): lab[wa[s]>.30]=1+i;lab[M=='cuirass']=0;lab[(wt_[s]>.5)&~np.isin(M,('blue','tabard','leather','leather2'))]=3+i
def visible(id_,q,nn,view,eps=.012):
    x,y=q[:,0].round().astype(int).clip(1,WW-2),q[:,1].round().astype(int).clip(1,H-2);best=np.zeros(n_,bool)
    for dx,dy in((0,0),(1,0),(-1,0),(0,1),(0,-1)):
        i=id_[y+dy,x+dx];d=np.where(i>=0,q[F[np.maximum(i,0)]][:,:,2].mean(1),-9);best|=(i>=0)&(q[:,2]>d-eps)
    return best
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
_,wd_=np.unique(np.round(V,4),axis=0,return_inverse=True);wd_=wd_.ravel();e_=np.concatenate([F[:,[0,1]],F[:,[1,2]]]);_,cp=connected_components(coo_matrix((np.ones(len(e_)),(wd_[e_[:,0]],wd_[e_[:,1]])),shape=(wd_.max()+1,)*2),directed=False);cp=cp[wd_]
PIECE=[]   # 어깨판·무릎판·깃·소매테 같은 딱딱한 조각은 통째로 움직인다
for c in np.unique(cp):
    i=np.where(cp==c)[0]
    if head[i[0]] or M[i[0]] in ('cloth','cuirass','boot','sole','tabard','cape'): continue
    if np.ptp(V[i],0).max()<(.36 if M[i[0]]!='leather' else .6): PIECE.append(i)
GROUP=[];CLEAN=np.zeros(n_,bool)   # 깨끗한 부품: 판과 금테를 한 덩어리로 움직이고 그림 대신 제 재질을 쓴다
if C_.get('clean',True):
    nk=J['neck_01'];CPg=[np.where((cp==c)&np.isin(M,('gold','leather2')))[0] for c in np.unique(cp[np.isin(M,('gold','leather2'))])]
    for i in PIECE:
        c=V[i].mean(0);kind=None
        if np.hypot(c[0]-nk[0],c[2]-nk[2])<.06 and abs(c[1]-nk[1])<.11 and M[i[0]] in ('blue','cloth','steel'): kind='collar'
        elif M[i[0]]=='steel' and np.ptp(V[i],0).max()>.12 and min(np.linalg.norm(c-J['upperarm_'+sd]) for sd in 'lr')<.11: kind='pauldron'
        elif M[i[0]] in ('leather','leather2','steel') and min(np.linalg.norm(c-(J['lowerarm_'+sd]+J['hand_'+sd])/2) for sd in 'lr')<.10 and np.ptp(V[i],0).max()>.08: kind='vambrace'
        elif M[i[0]]=='leather' and np.ptp(V[i],0)[0]>.2 and np.ptp(V[i],0)[1]<.12: kind='belt'
        if not kind: continue
        tr_=cKDTree(V[i]);al=[i]+[g for g in CPg if np.percentile(tr_.query(V[g])[0],80)<(.050 if LITE and kind=='pauldron' else .024)];GROUP.append((kind,i,np.concatenate(al)));CLEAN[np.concatenate(al)]=True
    for g in CPg:   # 천 소매 위의 금테(따로 떨어진 고리)
        if CLEAN[g[0]]: continue
        c=V[g].mean(0)
        for sd in 'lr':
            a_,b_=J['lowerarm_'+sd],J['hand_'+sd];tt=((c-a_)@(b_-a_))/((b_-a_)@(b_-a_))
            if .45<tt<1.1 and np.linalg.norm(c-(a_+tt*(b_-a_)))<.03 and len(g)>20: GROUP.append(('cuff',g,g));CLEAN[g]=True
    print('깨끗한 부품:',[(k_,len(a_)) for k_,_,a_ in GROUP])
COLP=np.zeros(n_,bool)
for k_,i_,_ in GROUP:
    if k_=='collar': COLP[i_]=True
HARD=np.zeros(n_,bool)
for i in PIECE: HARD[i]=True
for _,_,a_ in GROUP: HARD[a_]=True
HARD|=(M=='cuirass')&(V[:,1]>J['neck_01'][1]-.075)
LA0=cv2.cvtColor(cv2.GaussianBlur(im,(0,0),.8),cv2.COLOR_RGB2LAB).astype(float)
_s=np.hypot(LA0[...,1]-float(cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0,1]),LA0[...,2]-float(cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0,2]))<20;_s&=FG[1][4];_s[:int(y0+.30*(y1-y0))]=False;_s[int(y0+.68*(y1-y0)):]=False;_s=cv2.morphologyEx(_s.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5)));n__,l__,st__,_=cv2.connectedComponentsWithStats(_s);HAND=np.zeros((H,WW),np.uint8)
for i in range(1,n__):
    if st__[i,4]>.002*(y1-y0)**2: HAND|=(l__==i).astype(np.uint8)
HAND0=HAND.copy()
if HAND.any():
    hy,hx_=np.where(HAND>0);hc9=np.array([hx_.mean(),hy.min()+.25*np.ptp(hy)]);sj=J['upperarm_r'];sp9=np.array([CS+sj[2]*FR*SC,y1-(sj[1]-YB)*SC]);cv2.line(HAND,tuple(int(x) for x in sp9+[0,.05*(y1-y0)]),tuple(int(x) for x in hc9),1,int(.050*(y1-y0)))
HAND=cv2.dilate(HAND,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(41,41)))
RB9=H
if HAND.any():   # 옆 원화: 늘어뜨린 손을 지우고 양옆 천 무늬를 이어 그린다(치마 단·주름이 끊기지 않게)
    rb9=int(y1-(J['pelvis'][1]+.10-YB)*SC);hm9=cv2.dilate((HAND>0).astype(np.uint8),np.ones((3,3)))>0;ht9=np.where(HAND0.any(1))[0];ht9=int(ht9[0]+.25*np.ptp(ht9));sk9_=cv2.dilate(HAND0,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(17,17)))>0;hm9[ht9:]=sk9_[ht9:];pv9=None;RB9=rb9;art=im.astype(float);a0_=art.copy();fill9=np.zeros((H,WW),bool)
    GO9=(a0_[...,0]>135)&(a0_[...,0]-a0_[...,2]>55)&(a0_[...,1]>85)   # 가로 금단(치맛단)은 이어 그리고, 세로 금단은 번지지 않게 뺀다
    vr9=cv2.morphologyEx(GO9.astype(np.uint8),cv2.MORPH_OPEN,np.ones((int(.030*(y1-y0)),1),np.uint8))>0
    for r9 in range(rb9,H):
        x9=np.where(hm9[r9]&FG[1][4][r9])[0]
        if len(x9)<2: continue
        fg9=np.where(FG[1][4][r9])[0];l9,h9=max(x9[0]-1,fg9[0]+3),min(x9[-1]+1,fg9[-1]-3)
        if h9-l9<3: continue
        ed9=[]
        for c9 in (np.arange(max(l9-9,fg9[0]+3),l9+1),np.arange(h9,min(h9+9,fg9[-1]-2)+1)):   # 가장자리 몇 칸 중 천색(남색)만 골라 평균
            q9=a0_[r9,c9];z9=q9[(q9[:,2]>=q9[:,0]-4)&(q9.max(1)<150)];ed9.append(z9.mean(0) if len(z9)>=3 else None)
        if ed9[0] is None and ed9[1] is None:
            if pv9 is None: continue
            ed9=list(pv9)
        La,Ra=(ed9[0] if ed9[0] is not None else ed9[1]),(ed9[1] if ed9[1] is not None else ed9[0]);t9=np.linspace(0,1,h9-l9+1)[:,None];art[r9,l9:h9+1]=La*(1-t9)+Ra*t9;fill9[r9,l9:h9+1]=True;pv9=(La,Ra)
        HAND[r9]=0
    HAND[rb9:]=0
    HEM9=None;ys9,xs9=np.where(hm9[ht9:]);ys9+=ht9
    if len(ys9):   # 손에 가린 치맛단: 손 양옆의 금단을 찾아 다리 놓듯 잇는다
        runs=[]
        for xc in (xs9.min()-3,xs9.max()+3):
            g1=GO9[ht9:ys9.max()+40,xc]&~vr9[ht9:ys9.max()+40,xc];e1=np.diff(np.r_[0,g1.astype(int),0]);a1_=np.where(e1==1)[0];b1_=np.where(e1==-1)[0];k1=[(b_-a_,a_+ht9,b_+ht9) for a_,b_ in zip(a1_,b1_) if 5<=b_-a_<=.03*(y1-y0)];runs.append(max(k1)[1:] if k1 else None)
        if runs[0] and runs[1]:
            xl,xr=xs9.min()-3,xs9.max()+3;pd=5;pr=[a0_[np.linspace(u_-pd,d_+pd,40).round().astype(int),x_] for (u_,d_),x_ in zip(runs,(xl,xr))];HEM9=(xl,xr,runs,pr,pd)
    rg9=np.random.default_rng(7);gr9=cv2.GaussianBlur(rg9.normal(0,1,(H,WW)).astype(np.float32),(0,0),1.1)*5.;sm9=cv2.GaussianBlur(art.astype(np.float32),(0,0),1.5);art=np.where(fill9[...,None],sm9+gr9[...,None],art)   # 천 결을 살짝
    if HEM9:
        xl,xr,runs,pr,pd=HEM9
        for x_ in range(xl,xr+1):
            t_=(x_-xl)/max(xr-xl,1);u_=runs[0][0]*(1-t_)+runs[1][0]*t_-pd;d_=runs[0][1]*(1-t_)+runs[1][1]*t_+pd;rr9=np.arange(int(np.ceil(u_)),int(d_)+1);rr9=rr9[fill9[rr9,x_]];k9=(rr9-u_)/(d_-u_)*39
            for c_ in range(3): art[rr9,x_,c_]=np.interp(k9,np.arange(40),pr[0][:,c_]*(1-t_)+pr[1][:,c_]*t_)
        print('치맛단 이어 그림',runs)
    art=np.clip(art,0,255).astype(np.uint8);im=art.astype(im.dtype);LA0=cv2.cvtColor(cv2.GaussianBlur(im,(0,0),.8),cv2.COLOR_RGB2LAB).astype(float)
def noarm(view,sub,PP,nn,vis):   # 벨트 아래 몸통·다리는 팔을 치우고 본다(손을 지운 원화와 짝)
    if view not in 'rl' or RB9>=H: return vis
    NOA=~np.isin(lab[F[:,0]],(1,2));i2,q2=raster(PP,view,NOA if sub is None else sub&NOA);v2=visible(i2,q2,nn,view)&((PP[:,0]>0)==(view=='l'));me=(lab!=1)&(lab!=2)&(q2[:,1]>RB9);return np.where(me,v2,vis)
V0=V.copy();PP=pose(V,p);hist=[]
def overlap(PP):
    r=[]
    for v in 'fr': a=sil(PP,v);b=masks[v];r.append((a&b).sum()/(a|b).sum())
    return r
hist.append(overlap(PP));L_=.07
SG=C_.get('soft',1.);GN=C_.get('strength',1.);L_*=C_.get('reach',1.)
for rnd,(sg,g_) in enumerate(() if LITE else ((.070*SG,.9*GN),(.050*SG,.9*GN),(.036*SG,.8*GN),(.028*SG,.7*GN)) if C_.get('pull',True) else ()):
    nn=paint(None,PP);acc=np.zeros((n_,3));ww=np.zeros((n_,3))
    vn=np.zeros((n_,3));[np.add.at(vn,F[:,i],nn) for i in range(3)];vn/=np.linalg.norm(vn,axis=1)[:,None]+1e-9
    for view in 'fbrl':
        sub=None if view in 'fb' else ((PP[F][:,:,0].mean(1)>0)==(view=='l'));id_,q=raster(PP,view,sub);fl=flow(view,id_,nn);vis=visible(id_,q,nn,view)
        if view in 'rl': vis&=(PP[:,0]>0)==(view=='l')
        vis=noarm(view,sub,PP,nn,vis)
        fx=smp(fl,q[:,0],q[:,1]);mg=np.hypot(*fx.T);vis&=mg<L_*SC;dx,dy=fx[:,0]/SC/FR,-fx[:,1]/SC
        if view in 'rl': armz=(HAND[q[:,1].round().astype(int).clip(0,H-1),q[:,0].round().astype(int).clip(0,WW-1)]>0)&(lab!=1)&(lab!=2);vis&=~armz
        sv,sk_=snap(view,id_,q);sk_&=~head
        if view in 'rl': sk_&=(PP[:,0]>0)==(view=='l')
        if view in 'rl': sk_&=~armz
        sw_=C_.get('edge',2.5)*sk_*np.where(HARD,C_.get('edge_hard',.12),1.)
        if view in 'fb': acc[:,0]+=sw_*sv[:,0]/SC/FR*(1 if view=='f' else -1);ww[:,0]+=sw_;acc[:,1]-=sw_*sv[:,1]/SC;ww[:,1]+=sw_
        else: acc[:,2]+=sw_*sv[:,0]/SC/FR;ww[:,2]+=sw_;acc[:,1]-=sw_*sv[:,1]/SC*.5;ww[:,1]+=sw_*.5
        if view in 'fb': w=vis*(.15+np.abs(vn[:,2]));acc[:,0]+=w*dx*(1 if view=='f' else -1);ww[:,0]+=w;acc[:,1]+=w*dy;ww[:,1]+=w
        else: w=vis*(.15+np.abs(vn[:,0]));acc[:,2]+=w*dx;ww[:,2]+=w;acc[:,1]+=w*dy*.35;ww[:,1]+=w*.35
    dl=np.zeros((n_,3))
    for a in range(3):
        for l in range(5):   # 같은 팔다리 안에서만 부드럽게 퍼뜨린다
            me=lab==l;src=np.where((ww[:,a]>.1)&me&~head)[0]
            if len(src)<30: continue
            if len(src)>9000: src=src[::len(src)//9000+1]
            d,i=cKDTree(V[src]).query(V[me],k=min(48,len(src)));g=np.exp(-(d/sg)**2)+1e-9*np.exp(-d/.05);w=g*np.minimum(ww[src[i],a],3.);dl[me,a]=(w*(acc[src[i],a]/ww[src[i],a])).sum(1)/w.sum(1)
    vis_=(ww>.1)
    for i in PIECE:
        X=V[i]-V[i].mean(0);
        for a in range(3):
            j=vis_[i,a]
            if j.sum()<12: dl[i,a]=dl[i,a].mean();continue
            w=np.minimum(ww[i,a][j],1.);Q=np.c_[np.ones(len(i)),X];A_=Q[j]*w[:,None];lam=np.diag([1e-3,*(np.full(3,.0012*w.sum()))]);z_=acc[i,a][j]/ww[i,a][j];k_=np.median(z_);z_=np.clip(z_,k_-.03,k_+.03);dl[i,a]=Q@np.linalg.solve(A_.T@Q[j]+lam,A_.T@z_)
    top_=(M=='cuirass')&(V[:,1]>J['neck_01'][1]-.085)&(np.abs(V[:,0])>C_.get('strap',.085));ref_=np.where((M=='cuirass')&~top_&(V[:,1]>J['neck_01'][1]-.20))[0]
    if top_.any() and len(ref_)>20:   # 어깨끈·목둘레는 바로 아래 가슴판을 부드럽게 따라간다
        d_,ii_=cKDTree(V[ref_]).query(V[top_],k=min(60,len(ref_)));g_9=np.exp(-((d_-d_[:,:1])/.05)**2)+1e-9;dl[top_]=(dl[ref_][ii_]*g_9[...,None]).sum(1)/g_9.sum(1)[:,None]
    for kind,i,al in GROUP:
        c0=V[i].mean(0);Q=np.c_[np.ones(len(i)),V[i]-c0];K_=np.linalg.lstsq(Q.T@Q+np.diag([0,1e-4,1e-4,1e-4]),Q.T@dl[i],rcond=None)[0];dl[al]=np.c_[np.ones(len(al)),V[al]-c0]@K_
    # 머리 쪽으로 갈수록 덜 당긴다(머리는 전용 원화로 이미 맞췄다)
    keep=np.clip((J['neck_01'][1]+.03-V[:,1])/.05,0,1);keep=np.where(head,0,np.where(CLEAN,1,keep));hand=np.clip(wt(ends('l',FING)+ends('r',FING)),0,1);keep=keep*(1-hand*(M=='hand'))
    mv=dl*keep[:,None]*g_
    for sd in 'lr':   # 손은 손목을 통째로 따라간다
        hi=(M=='hand')&(wa[sd]>.3);cw=PP[hi][np.argsort(np.linalg.norm(V[hi]-J['hand_'+sd],axis=1))[:60]].mean(0);ne=(~head)&(wl[sd]>.4)&(np.linalg.norm(PP-cw,axis=1)<.075)
        if hi.any() and ne.sum()>10: mv[hi]=np.median(mv[ne],0)
    PP=PP+mv;hist.append(overlap(PP));L_*=.7
V=pose(PP,p,True)
if not LITE:   # 겉모습이 움직인 만큼 뼈마디도 옮긴다(팔꿈치·무릎이 제자리에서 꺾이게)
    DV=V-V0;JO={k:np.asarray(v).copy() for k,v in J.items()}
    for sd in 'lr':
        hi=(M=='hand')&(wa[sd]>.3);hd_=DV[hi].mean(0) if hi.any() else 0
        for nm in JO:
            if not nm.endswith('_'+sd): continue
            arm=any(t_ in nm for t_ in ARM);leg_=any(t_ in nm for t_ in ('calf','knee','foot','ankle','ball'))
            if any(t_ in nm for t_ in FING): J[nm]=JO[nm]+hd_;continue
            if not(arm or leg_) or 'clavicle' in nm: continue
            me=(~head)&np.isin(M,('cloth','boot','steel'))&((wa if arm else wt_)[sd]>.3);dd=np.linalg.norm(V0[me]-JO[nm],axis=1);w_=np.exp(-(dd/.05)**2)+1e-9;k_=1. if 'upperarm' not in nm else .5;J[nm]=JO[nm]+k_*(DV[me]*w_[:,None]).sum(0)/w_.sum()
if not LITE: np.savez(HI,ph=ph,sc=[SC,YB,CS],V0=VR,D=V-VR,M=M,J=np.array({k:np.asarray(v) for k,v in J.items()},dtype=object))
else:
    V=VR.copy()
    for m in SL:
        sl=SL[m];hm=HQ['M']==m
        if not hm.any(): hm=HQ['M']!=''
        d,i=cKDTree(HQ['V0'][hm]).query(VR[sl],k=4);w=1/(d+1e-4)**2;V[sl]+=(HQ['D'][hm][i]*w[...,None]).sum(1)/w.sum(1)[:,None]
    J={k:np.asarray(v) for k,v in HQ['J'].item().items()};PP=pose(V,p);hist.append(overlap(PP))
def measure_collar():   # 앞 그림: 목이 가장 가는 줄 아래에서 다시 넓어지는 곳이 깃 윗단. 옆 그림: 같은 높이의 앞뒤 깊이
    a=masks['f'];c=int(cf);hwid=np.array([(a[r_,c-90:c+90].sum())/2 for r_ in range(y0,y1)],float);hwid=np.convolve(hwid,np.ones(3)/3,'same');h=y1-y0;q0=int(.095*h);q1=int(.185*h);rn=q0+int(np.argmin(hwid[q0:q1]));wn=hwid[rn];seg=hwid[rn:rn+int(.05*h)];wc=np.median(hwid[rn+int(.012*h):rn+int(.028*h)])
    if wc<wn*1.04: rt=rn
    else: rt=rn+int(np.argmax(seg>wn+(wc-wn)*.5))
    rb=rt+int(np.argmax(hwid[rt:rt+int(.09*h)]>wc*1.38)) or rt+int(.035*h);wt_0=hwid[rt+2:rt+5].mean();m=masks['r'];row=[np.where(m[y0+rt+d_])[0] for d_ in (4,6,8)];x0_=np.median([x.min() for x in row]);x1_=np.median([x.max() for x in row])
    return y0+rt,y0+rb,wt_0/SC/FR,(x0_-CS)/SC/FR,(x1_-CS)/SC/FR
def rayhit(c0,dr,T,n):   # 목 중심에서 밖으로 쏜 선이 갑옷 겉면에 닿는 거리와 그 자리 법선
    a=T[:,0];e1=T[:,1]-a;e2=T[:,2]-a;s_=c0-a;q=np.cross(s_,e1);tt=np.full(len(dr),np.nan);nn=np.array(dr,float).copy()
    for i,d in enumerate(dr):
        h=np.cross(d,e2);dt=(e1*h).sum(1);dt=np.where(np.abs(dt)<1e-12,1e-12,dt);u=(s_*h).sum(1)/dt;v=(q*d).sum(1)/dt;t=(e2*q).sum(1)/dt;ok=np.where((u>=-1e-4)&(v>=-1e-4)&(u+v<=1.0001)&(t>.02))[0]
        if len(ok): k=ok[t[ok].argmax()];tt[i]=t[k];nn[i]=n[k]
    return tt,nn
def sph(P,c0):
    d=P-c0;return np.arctan2(d[...,0],d[...,2]),np.arctan2(d[...,1],np.hypot(d[...,0],d[...,2]))
def sdir(th,ph): return np.stack([np.sin(th)*np.cos(ph),np.sin(ph),np.cos(th)*np.cos(ph)],-1)
def fillp(y):   # 고리 모양 자료의 빈 칸 메우기
    i=np.arange(len(y));g=~np.isnan(y)
    return np.interp(i,np.r_[i[g]-len(y),i[g],i[g]+len(y)],np.tile(y[g],3)) if g.any() else y
COL_=None
if not LITE and any(k_=='collar' for k_,_,_ in GROUP):
    rt,rb,hw_,zb_,zf_=measure_collar();yt=(y1-rt)/SC+YB;yb_=(y1-rb)/SC+YB-C_.get('collar_down',.050);COL_=(yt,yb_,hw_*C_.get('collar_wide',1.),zb_,zf_)
    NM={}   # 원화에서 깃·안감이 보이는 자리(가슴판 목둘레 안쪽): 천색과 살색이 이어진 덩어리를 위로 채운다
    lab9=cv2.cvtColor(cv2.GaussianBlur(im,(0,0),1.),cv2.COLOR_RGB2LAB).astype(float);ls9=cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float)
    for v9,c9 in (('f',cf),('b',cb)):
        r0=int(rt);r1=int(rt+.13*(y1-y0));W9=int(.20*SC);x0=int(c9-W9);z9=lab9[r0:r1,x0:x0+2*W9];nv=(z9[...,2]<118)&(z9[...,0]<112);sk9=np.hypot(z9[...,1]-ls9[1],z9[...,2]-ls9[2])<16;q9=cv2.morphologyEx((nv|sk9).astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)));n9,l9,s9,_=cv2.connectedComponentsWithStats(q9);hw9=int(COL_[2]*FR*SC*1.1);keep9=[k for k in range(1,n9) if s9[k,4]>40 and (l9[2:int(.045*(y1-y0)),W9-hw9:W9+hw9]==k).sum()>25];m9=np.isin(l9,keep9).astype(np.uint8);m9=cv2.morphologyEx(np.pad(m9,20),cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(19,19)))[20:-20,20:-20]>0
        low=np.where(m9.any(0),m9.shape[0]-1-np.argmax(m9[::-1],axis=0),-1);full9=np.arange(m9.shape[0])[:,None]<=low[None];M9=np.zeros((H,WW),bool);M9[r0:r1,x0:x0+2*W9]=full9;M9[y0:r0,x0:x0+2*W9]=(low>=0)[None];NM[v9]=M9;xs9=np.where(low>=0)[0];NM[v9+'p']=((xs9+x0-c9)/SC/FR*(1 if v9=='f' else -1),(y1-(low[xs9]+r0))/SC+YB)
        print('목둘레 %s: 반폭 %.0fmm, 가장 낮은 곳 %.0f줄'%(v9,np.abs(NM[v9+'p'][0]).max()*1000,low.max()+r0))
    cv2.imwrite(OUT+'neck_mask.png',((NM['f']|NM['b'])*255).astype(np.uint8))
    from scipy.ndimage import gaussian_filter1d as g1_
    cu8=np.where(M=='cuirass')[0];xb=np.arange(.055,C_.get('strap_out',.112),.006);dy8=[]   # 깃 옆 어깨선: 원화 윤곽보다 낮으면 그만큼 올린다
    for x_ in xb:
        hh=[]
        for v9,c9 in (('f',cf),('b',cb)):
            for sg in (1,-1):
                cx_=int(round(c9+sg*x_*SC*FR));r0=int(rt+.11*(y1-y0));col=masks[v9][:r0,cx_];k_=np.where(~col)[0]
                if len(k_): hh.append((y1-(k_[-1]+1))/SC+YB)
        md=cu8[np.abs(np.abs(V[cu8,0])-x_)<.012];dy8.append(np.median(hh)-np.percentile(V[md,1],98) if len(hh) and len(md)>2 else np.nan)
    dy8=np.array(dy8)
    if (~np.isnan(dy8)).sum()>3:
        g8=~np.isnan(dy8);dy8=g1_(np.interp(xb,xb[g8],np.clip(dy8[g8],0,C_.get('shoulder_up',.030))),1.5);tp8=np.array([np.percentile(V[cu8[np.abs(np.abs(V[cu8,0])-x_)<.014],1],98) if (np.abs(np.abs(V[cu8,0])-x_)<.014).any() else np.nan for x_ in xb]);tp8=np.interp(xb,xb[~np.isnan(tp8)],tp8[~np.isnan(tp8)]);ax8=np.abs(V[cu8,0]);w8=np.clip((V[cu8,1]-(np.interp(ax8,xb,tp8)-.09))/.07,0,1);w8=w8*w8*(3-2*w8)*np.clip((ax8-.03)/.03,0,1)*np.clip((xb[-1]+.022-ax8)/.022,0,1);V[cu8,1]+=w8*np.interp(ax8,xb,dy8);print('어깨선 올림 최대 %.0fmm'%(dy8.max()*1000))
    CUV=V[M=='cuirass'];CUN=N[M=='cuirass'];TH=np.linspace(0,2*np.pi,96,endpoint=False);BOT=[]   # 0=앞
    # 목둘레 선 하나: 원화에서 딴 앞·뒤 선을 갑옷 면 위에 올리고, 옆(어깨 위)은 부드럽게 잇는다. 깃·금테·갑옷 절단이 모두 이 선을 쓴다
    imf=im.astype(float);GO8=(imf[...,0]>120)&(imf[...,0]-imf[...,2]>45);wd8=[]   # 원화 금테 폭을 잰다
    for v9,c9,sg9 in (('fp',cf,1),('bp',cb,-1)):
        for x_,y_ in zip(*NM[v9]):
            if abs(x_)>.075: continue
            cx_=int(round(c9+x_*sg9*SC*FR));ry=int(round(y1-(y_-YB)*SC));col=GO8[ry-6:ry+30,cx_];k_=np.where(col)[0]
            if len(k_)>3: wd8.append((k_[0]-6+(np.argmin(col[k_[0]:]) or 1)/2,(np.argmin(col[k_[0]:]) or 1),sg9))
    wd8=np.array(wd8).reshape(-1,3);tf9,tb9=[(np.median(wd8[wd8[:,2]==sg],0)/SC if (wd8[:,2]==sg).sum()>6 else np.array([.011,.02,0])) for sg in (1,-1)];tw9=(tf9+tb9)/2;print('금테 앞 %s 뒤 %s'%((tf9*1000).round(),(tb9*1000).round()));kf9=np.cos(TH)*.5+.5;kf9=kf9*kf9*(3-2*kf9);tw9[1]=np.clip(tw9[1],.012,.036);print('금테: 가운데 %.0fmm 아래, 폭 %.0fmm'%(tw9[0]*1000,tw9[1]*1000))
    nk9=J['neck_01'];NC=np.array([0,nk9[1]-C_.get('ring_center',.10),nk9[2]]);tq,pq=[],[]
    for v9,sg9 in (('fp',1),('bp',-1)):
        px,py=NM[v9];ke=np.abs(px)<.90*np.abs(px).max();px,py=px[ke],py[ke];se=CUN[:,2]*sg9>-.1;cu9=CUV[se];zz=np.median(cu9[cKDTree(cu9[:,:2]).query(np.c_[px,py],k=6)[1]][:,:,2],1);a_,b_=sph(np.c_[px,py,zz],NC);tq.append(a_);pq.append(b_)
    tq=np.concatenate(tq);pq=np.concatenate(pq);dth=np.abs((TH[:,None]-tq[None]+np.pi)%(2*np.pi)-np.pi);wq=np.exp(-(dth/.08)**2)+2e-3*np.exp(-(dth/.45)**2)+1e-9;PHR=g1_((wq*pq[None]).sum(1)/wq.sum(1),2.4,mode='wrap')
    Fc=F[M[F[:,0]]=='cuirass'];Tc=V[Fc];Nc=N[Fc].mean(1);Nc/=np.linalg.norm(Nc,axis=1)[:,None]+1e-9;rt9,rn9=rayhit(NC,sdir(TH,PHR),Tc,Nc);print('목둘레 선: %d/%d 곳이 갑옷에 닿음'%((~np.isnan(rt9)).sum(),len(TH)));_r0=np.nanmedian(rt9);PHR=PHR-C_.get('ring_shift',np.clip(tf9[0]*kf9+tb9[0]*(1-kf9),.004,.030)/fillp(rt9));rt9,rn9=rayhit(NC,sdir(TH,PHR),Tc,Nc);rt9=g1_(fillp(rt9),2.6,mode='wrap');RG=NC+sdir(TH,PHR)*rt9[:,None];RN=g1_(rn9,3.,axis=0,mode='wrap');RN/=np.linalg.norm(RN,axis=1)[:,None]
    # 밑판: 갑옷에 구멍 난 자리(어깨 위)가 비어 보이지 않게 선 바깥으로 얇은 강철 띠를 깐다
    YP=[RG]
    for k9 in range(1,7): t9,_n=rayhit(NC,sdir(TH,PHR-k9*.075),Tc,Nc);t9=np.where(np.abs(t9-np.nanmedian(t9))>.12,np.nan,t9);t9=g1_(fillp(t9),1.2,mode='wrap');YP.append(NC+sdir(TH,PHR-k9*.075)*(t9-.0025-.0055*min(k9,2))[:,None])
    YP=np.array(YP);pa9=np.arctan2(RG[:,0],RG[:,2]-(zb_+zf_)/2)%(2*np.pi);o9=np.argsort(pa9);inn=RG-RN*.009;inn[:,[0,2]]*=.965;inn[:,1]-=.004;BOT=np.stack([np.interp(TH,np.r_[pa9[o9]-2*np.pi,pa9[o9],pa9[o9]+2*np.pi],np.tile(inn[o9,c_],3)) for c_ in range(3)],1)
    for kind,i,al in GROUP:
        if kind!='collar': continue
        lo_,hi_=V0[i].min(0),V0[i].max(0);cz0=(zb_+zf_)/2;A0,B0=COL_[2],(zf_-zb_)/2;nrm=(V0[al]-lo_)/(hi_-lo_)*2-1;th9=np.arctan2(nrm[:,0],nrm[:,2]);rn=np.hypot(nrm[:,0],nrm[:,2])
        # 높이 비율: 같은 방위의 판 아래·위 사이
        pn=(V0[i]-lo_)/(hi_-lo_)*2-1;pt=np.arctan2(pn[:,0],pn[:,2]);pr=np.hypot(pn[:,0],pn[:,2]);ba=np.round((pt+np.pi)/(2*np.pi)*60).astype(int);bl=np.array([pn[ba==b_,1].min() if (ba==b_).any() else np.nan for b_ in range(61)]);bh=np.array([pn[ba==b_,1].max() if (ba==b_).any() else np.nan for b_ in range(61)]);gk=~np.isnan(bl);bx=np.arange(61);f_b=lambda a,y_:np.interp((a+np.pi)/(2*np.pi)*60,bx[gk],y_[gk])
        t_=(nrm[:,1]-f_b(th9,bl))/(f_b(th9,bh)-f_b(th9,bl));tc=np.clip(t_,-.06,1.06);tr9=cKDTree(np.c_[np.sin(pt),np.cos(pt),pn[:,1]*.6]);off=(rn-pr[tr9.query(np.c_[np.sin(th9),np.cos(th9),nrm[:,1]*.6])[1]])*A0
        op=C_.get('collar_open',.30);sg=np.sign(th9)+(th9==0);ta=np.abs(th9)
        def surf9(ta,t,sg):
            u_=np.clip(1-t,0,1.05);cl=1-.90*u_;a2=np.where(ta>op,np.pi-(np.pi-ta)*(np.pi-op*cl)/(np.pi-op),ta*cl)*sg;top=np.stack([A0*np.sin(a2),yt-.030*np.clip(np.cos(a2)*.5+.5,0,1)*C_.get('collar_slope',.9)+(t-1)*.03*(t>1),cz0+B0*np.cos(a2)],1);k_=(a2%(2*np.pi))/(2*np.pi)*96;B9=np.stack([np.interp(k_,np.arange(97),np.r_[BOT[:,c_],BOT[0,c_]]) for c_ in range(3)],1);md=top*[1.04,0,1.0]+np.array([0,1,0])*(B9[:,1:2]*.62+top[:,1:2]*.38);md[:,2]=cz0+(top[:,2]-cz0)*1.04;u_=u_[:,None];return top*(1-u_)**2+md*2*u_*(1-u_)+B9*u_**2
        P9=surf9(ta,tc,sg);e9=1e-3;da=surf9(ta+e9,tc,sg)-P9;dt=surf9(ta,tc-e9,sg)-P9;n9=np.cross(da,dt)*sg[:,None];n9/=np.linalg.norm(n9,axis=1)[:,None]+1e-12;ow=np.sign((n9*np.stack([P9[:,0],np.zeros(len(P9)),P9[:,2]-cz0],1)).sum(1).mean());n9*=ow;V[al]=P9+n9*off[:,None]
        # 법선도 새 모양으로
        fa=np.isin(F[:,0],al);gn=np.zeros((n_,3));nf=np.cross(V[F[fa,1]]-V[F[fa,0]],V[F[fa,2]]-V[F[fa,0]]);[np.add.at(gn,F[fa][:,k_],nf) for k_ in range(3)];gn/=np.linalg.norm(gn,axis=1)[:,None]+1e-12;s0=np.sign((gn[al]*N[al]).sum(1));s0[s0==0]=1;N[al]=gn[al]*s0[:,None]
    # 목둘레 금테 마감: 오려낸 선을 따라 얇은 테를 두른다
    RG=RG+RN*C_.get('ring_up',.0025)
    np.savez(OUT+'neck.npz',f=NM['f'],b=NM['b'],N=N,RG=RG,RN=RN,NC=NC,TH=TH,PHR=PHR,YP=YP,TW=np.clip(tf9[1]*kf9+tb9[1]*(1-kf9),.014,.034))
    # 목은 깃 안에
    fm=M=='face';q_=V[fm];cz_=(zb_+zf_)/2;rho=np.hypot(q_[:,0]/COL_[2],(q_[:,2]-cz_)/((zf_-zb_)/2));lim=.86-.22*np.clip((yt-.02-q_[:,1])/.05,0,1);ef=np.clip((yt+.030-q_[:,1])/.034,0,1);ef=ef*ef*(3-2*ef)*np.clip(1.15-wt(['head'])[fm]*1.3,0,1)*np.clip((zf_+.012-q_[:,2])/.02,0,1);k_=np.where(rho>lim,lim/np.maximum(rho,1e-6),1.);k_=1-(1-k_)*ef;q_=q_.copy();q_[:,0]*=k_;q_[:,2]=cz_+(q_[:,2]-cz_)*k_;V[fm]=q_
    print('깃: 윗단 %.0f줄 아랫단 %.0f줄 반폭 %.0fmm 깊이 %.0fmm'%(rt,rb,hw_*1000,(zf_-zb_)*1000));PP=pose(V,p);D_=np.load(HI,allow_pickle=True);D_={k:D_[k] for k in D_.files};D_['D']=V-VR;np.savez(HI,**D_)
print('원화 겹침(정면/옆):',' → '.join('%.0f/%.0f'%(a*100,b*100) for a,b in hist),' 평균 이동 %.1fmm'%(np.linalg.norm(V-V0,axis=1)[~head].mean()*1000))
def reskin(i,al,mk):   # 판(가로세로 격자)을 새 모양으로 갈아 끼우고, 붙어 있는 금테도 같은 자리로 옮긴다. mk(t,u)->점: t 안쪽0→바깥1, u 앞0→뒤1
    q=D[M[i[0]]];u2=np.array(q['u2'],float).reshape(-1,2)[i-SL[M[i[0]]].start];ua,ub=u2[:,1],u2[:,0];a_=np.unique(ua.round(3)).size;b_=np.unique(ub.round(3)).size;X0=VR0[i];ga=np.polyfit(ua,np.abs(X0[:,0]),1)[0];t=ua if ga>0 else 1-ua;gz=np.polyfit(ub,X0[:,2],1)[0];u=ub if gz<0 else 1-ub
    from scipy.interpolate import RegularGridInterpolator as RGI
    tt=np.unique(t.round(3));uu=np.unique(u.round(3));GR9=np.zeros((len(tt),len(uu),3));GR9[np.searchsorted(tt,t.round(3)),np.searchsorted(uu,u.round(3))]=X0;I9=RGI((tt,uu),GR9,bounds_error=False,fill_value=None);old=lambda tq,uq:I9(np.c_[np.clip(tq,tt[0],tt[-1]),np.clip(uq,uu[0],uu[-1])])
    near=cKDTree(X0).query(VR0[al])[1];gm=M[al]=='gold';ed=[np.where(q)[0] for q in (t<tt[0]+1e-6,t>tt[-1]-1e-6,u<uu[0]+1e-6,u>uu[-1]-1e-6)];dd9=np.stack([cKDTree(X0[q]).query(VR0[al])[0] for q in ed],1);nn9=np.stack([q[cKDTree(X0[q]).query(VR0[al])[1]] for q in ed],1)
    lc=cp[al];   # 금테 조각마다 어느 가장자리 것인지 정한다
    for c in np.unique(lc[gm]): q=lc==c;e9=np.median(dd9[q],0).argmin();near[q]=nn9[q,e9]
    tn,un=t[near],u[near];gt,gu=[x.ravel() for x in np.meshgrid(np.linspace(0,1,9),np.linspace(0,1,17))];nz_=lambda v:v/(np.linalg.norm(v,axis=1)[:,None]+1e-9)
    def frame(f):
        et,eu=.06,.03;p0=f(tn,un);a1=nz_(f(np.clip(tn+et,0,1),un)-f(np.clip(tn-et,0,1),un));b1=f(tn,np.clip(un+eu,0,1))-f(tn,np.clip(un-eu,0,1));b1=nz_(b1-a1*(a1*b1).sum(1)[:,None]);n1=np.cross(a1,b1);ce=f(gt,gu).mean(0);n1*=np.sign(np.median((n1*(p0-ce)).sum(1)));return p0,a1,b1,n1
    p0,a0,b0,n0=frame(old);off=VR0[al]-X0[near];p1,a1,b1,n1=frame(mk);k9=C_.get('pauldron_rim',.80);cw9=np.clip(np.cos((un*2-1)*np.radians(80))**.72*1.25,.34,1)[:,None]*C_.get('pauldron_band',.95)
    return p1+a1*(off*a0).sum(1)[:,None]*k9*cw9+b1*(off*b0).sum(1)[:,None]*k9+n1*((off*n0).sum(1)[:,None]*1.0+.0015*(near>=0)[:,None]*(M[al]=='gold')[:,None])
def renorm(al):
    fa=np.isin(F[:,0],al);gn=np.zeros((n_,3));nf=np.cross(V[F[fa,1]]-V[F[fa,0]],V[F[fa,2]]-V[F[fa,0]]);[np.add.at(gn,F[fa][:,k_],nf) for k_ in range(3)];gn/=np.linalg.norm(gn,axis=1)[:,None]+1e-12;s0=np.sign((gn[al]*N[al]).sum(1));s0[s0==0]=1;N[al]=gn[al]*s0[:,None]
def measure_pauldron(g):   # g=+1 왼쪽(그림 오른쪽)
    a=masks['f'];h=y1-y0;col=lambda d:int(round(cf+g*d));rows=np.arange(int(y0+.17*h),int(y0+.33*h));xo=[]
    for r_ in rows:
        d=0;c=int(cf)
        q=np.where(a[r_,c:] if g>0 else a[r_,:c+1][::-1])[0];xo.append(q[q<.20*h].max())
    xo=np.convolve(np.array(xo,float),np.ones(3)/3,'same');k=None
    for k_ in range(int(.02*h),len(xo)-14):   # 어깨판 끝: 바깥 윤곽이 튀어나왔다가 소매로 들어가는 첫 자리
        if xo[k_]>=xo[k_-6:k_+8].max()-.01 and xo[k_]-xo[k_:k_+14].min()>=2.5: k=k_;break
    if k is None: k=int(.065*h)
    rs,xs=rows[k],xo[k]
    top=np.array([np.argmax(a[y0+int(.10*h):,col(d)])+y0+int(.10*h) for d in range(int(xs)+1)],float);top=np.convolve(np.pad(top,3,'edge'),np.ones(7)/7,'valid');q=range(int(.34*xs),int(.72*xs));xt=None
    for d in q:
        if top[d]<=top[d-6]-.6 and top[d]<=top[d+5]: xt=d;break
    if xt is None: xt=int(.50*xs)
    P=np.array([.72*xs,rs+.018*h]);f0=np.arctan2(P[1]-top[xt],xt-P[0]);f1=np.arctan2(P[1]-rs,xs-P[0]);ph=np.linspace(f0,f1,40);R=[]
    for f in ph:
        t=np.arange(8,140.);x=(cf+g*(P[0]+np.cos(f)*t)).round().astype(int).clip(0,WW-1);y=(P[1]-np.sin(f)*t).round().astype(int).clip(0,H-1);o=np.where(~a[y,x])[0];R.append(t[o[0]] if len(o) else 60)
    R=np.convolve(np.pad(np.array(R,float),3,'edge'),np.ones(7)/7,'valid');zj=CS+J['upperarm_l'][2]*FR*SC;w9=lab9_[int(rs-8):int(rs+22),int(zj-.085*h):int(zj+.085*h)];gd9=((w9[...,2]>150)&(w9[...,0]>95)).any(0);z=np.where(gd9)[0]
    rw=int(rs+.032*h);nv9=(LA0[rw-2:rw+3,:,2]<120).mean(0)>.5;q0=int(zj)
    while not nv9[q0] and q0<WW-2 and q0<zj+.03*h: q0+=1
    l9=r9=q0
    while nv9[l9-1]: l9-=1
    while nv9[r9+1]: r9+=1
    sw=r9-l9;z0,z1=((l9+r9)/2-sw*.69,(l9+r9)/2+sw*.69) if .05*h<sw<.11*h else (zj-.053*h,zj+.053*h)
    return dict(P=P,ph=ph,R=R,z=((z0+z1)/2,(z1-z0)/2),xs=xs,rs=rs)
lab9_=LA0
if not LITE:
    VR0=V0.copy();PQ=pose(V,p);JR=JO
    for kind,i,al in GROUP:
        if kind=='pauldron':
            g=1 if V[i][:,0].mean()>0 else -1;m_=measure_pauldron(g);print('어깨판 %s: 바깥 %.0f점 아랫단 %.0f줄 안쪽 각 %.0f° 깊이 %.0f점'%('왼' if g>0 else '오른',m_['xs'],m_['rs'],np.degrees(m_['ph'][0]),m_['z'][1]*2));pm=np.radians(80)
            def mk(t,u,m_=m_,g=g):
                f=m_['ph'][0]+(m_['ph'][-1]-m_['ph'][0])*t;R=np.interp(t,np.linspace(0,1,40),m_['R'])*1.0;ps=(u*2-1)*pm;c=np.cos(ps)**.72;x=m_['P'][0]+R*np.cos(f)*c-C_.get('pauldron_bow',.019)*(y1-y0)*np.sin(np.pi*np.clip(c,0,1))*(1-t)**2;y=m_['P'][1]-R*np.sin(f)*c;z=m_['z'][0]-m_['z'][1]*np.sin(ps)/np.sin(pm);return np.stack([g*x/SC/FR,(y1-y)/SC+YB,(z-CS)/SC/FR],1)
            PQ[al]=reskin(i,al,mk)
        elif kind=='belt':   # 허리띠: 높이는 가죽색이 이어진 줄, 폭은 허리 윤곽
            lb=cv2.cvtColor(np.uint8([[PAL['leather']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float);cx=int(cf+.045*(y1-y0));r0,r1=int(y0+.34*(y1-y0)),int(y0+.47*(y1-y0));br=(np.abs(LA0[r0:r1,cx-3:cx+4,1:]-lb[1:]).max(2)<14).mean(1)>.5;q=np.where(br)[0]
            if len(q)>8:
                sp=np.split(q,np.where(np.diff(q)>3)[0]+1);sp=max(sp,key=len);t9,b9=sp[0]+r0,sp[-1]+r0;rm=(t9+b9)//2;a=masks['f'][rm];l_=int(cf);r_=int(cf)
                while a[l_-1]: l_-=1
                while a[r_+1]: r_+=1
                hw=(r_-l_)/2/SC/FR;yc=(y1-(t9+b9)/2)/SC+YB;hh=(b9-t9)/2/SC;X=PQ[i];c=(X.max(0)+X.min(0))/2;e_=(X.max(0)-X.min(0))/2;tq=np.isin(M,('cuirass','cloth'))&(lab==0)&(np.abs(PQ[:,1]-yc)<.03)&(np.abs(PQ[:,0])<.10);zq=PQ[tq][:,2];zc=(zq.max()+zq.min())/2 if tq.sum()>20 else c[2];zh=np.ptp(zq)/2+.014 if tq.sum()>20 else e_[2];sx=np.clip(hw/e_[0],.7,1.1);sz=np.clip(zh/e_[2],.6,1.1);PQ[al]=np.array([0,yc,zc])+(PQ[al]-[0,c[1],c[2]])*[sx,np.clip(hh/e_[1],.4,1.2),sz];print('허리띠: %d~%d줄 반폭 %.0fmm'%(t9,b9,hw*1000))
    for sd,g in (('l',1),('r',-1)):
        j9=pose(np.repeat(J['upperarm_'+sd][None],n_,0),np.zeros(4))[0];c9=(M=='cloth')&(wa[sd]>.02);d9=PQ[c9]-j9;k9=np.exp(-((d9[:,1]+.075)/.045)**2)*np.exp(-(np.linalg.norm(d9,axis=1)/.15)**4)*np.clip((.03-g*d9[:,0])/.05,0,1);PQ[c9]+=np.stack([-g*C_.get('armpit',.034)*k9,-.012*k9,0*k9],1)
    V=pose(PQ,p,True)
    for sd in 'lr':
        a0,b0=JR[('lowerarm_'+sd)],JR[('hand_'+sd)];a1,b1=J['lowerarm_'+sd],J['hand_'+sd];cu=[]
        for kind,i,al in GROUP:
            if kind=='cuff' and np.linalg.norm(V0[i].mean(0)-b0)<.25: cu.append((((V0[i].mean(0)-a0)@(b0-a0))/((b0-a0)@(b0-a0)),al))
        cu.sort(key=lambda q:q[0]);tg=C_.get('cuff_at',[.70,.97]) if len(cu)==2 else [q[0] for q in cu];nz1=lambda v:v/np.linalg.norm(v);u0,u1=nz1(b0-a0),nz1(b1-a1);ax_=np.cross(u0,u1);c_=u0@u1;K9=np.array([[0,-ax_[2],ax_[1]],[ax_[2],0,-ax_[0]],[-ax_[1],ax_[0],0]]);R9=np.eye(3)+K9+K9@K9/(1+c_)
        for (t0,al),tt in zip(cu,tg):
            c0=a0+(b0-a0)*t0;c1=a1+(b1-a1)*tt;sl9=np.isin(M,('cloth','blue','tabard'))&(wl[sd]>.3)&~CLEAN;d=V[sl9]-c1;ne=np.abs(d@u1)<.018
            if ne.sum()<8: ne=np.abs(d@u1)<.05
            rr=d[ne]-(d[ne]@u1)[:,None]*u1;cc=rr.mean(0);q9=(V0[al]-c0)@R9.T;rad=q9-(q9@u1)[:,None]*u1;r0=np.percentile(np.linalg.norm(rad,axis=1),30);r1=np.percentile(np.linalg.norm(rr-cc,axis=1),92)+.001
            hq=(M=='hand')&(np.linalg.norm(V-b1,axis=1)<.12);hd=V[hq]-b1;hn=np.abs(hd@u1)<.012
            if tt==max(tg) and hn.sum()>8:   # 손목 금테는 손목 가운데에, 손목보다 조금만 크게
                hr=hd[hn]-(hd[hn]@u1)[:,None]*u1;hc=hr.mean(0);rw=np.percentile(np.linalg.norm(hr-hc,axis=1),95);cc=hc+(cc-hc)*.25;r1=np.clip(r1,rw+.007,rw+C_.get('cuff_gap',.016))
            V[al]=c1+cc+rad*(r1/r0)+((q9@u1)*.85)[:,None]*u1
            z9=(V[al]-c1)@u1;q8=V[al]-c1-cc;q8=q8-(q8@u1)[:,None]*u1;ri=np.percentile(np.linalg.norm(q8,axis=1),8)-.002   # 소매가 금테를 뚫지 않게 안으로 넣는다
            last=tt==max(tg);h9=V[sl9]-c1;zz9=h9@u1;h8=h9-cc;h8=h8-(h8@u1)[:,None]*u1;rh=np.linalg.norm(h8,axis=1);lo9,hi9=z9.min()-.002,z9.max()+.002
            f9=np.clip((zz9-lo9+.014)/.014,0,1)*(1. if last else np.clip((hi9+.014-zz9)/.014,0,1));kk=np.minimum(1,ri/np.maximum(rh,1e-5));V[sl9]-=h8*((1-kk)*f9)[:,None]
        for _,al in cu: renorm(al)
        for kind,i,al in GROUP:   # 팔보호대: 팔 축에 똑바로, 굵기는 양 끝 소매에 맞춘 둥근 통
            if kind!='vambrace' or np.linalg.norm(V0[i].mean(0)-(a0+b0)/2)>.16: continue
            L0=np.linalg.norm(b0-a0);L1=np.linalg.norm(b1-a1);q9=(V0[al]-a0)@R9.T;z9=q9@u1;rad=q9-z9[:,None]*u1;zi=(V0[i]-a0)@R9.T@u1;zl,zh=np.percentile(zi,[1,99]);va=C_.get('vamb_at',[max(zl/L0,.18),min(zh/L0,.96)]);tz=(z9-zl)/(zh-zl);nz_=(va[0]+(va[1]-va[0])*tz)*L1
            sl9=np.isin(M,('cloth','blue'))&(wl[sd]>.3)&~CLEAN;d=V[sl9]-a1;zs=d@u1;rs=d-zs[:,None]*u1;ce=[];rr=[]
            for f9 in (.08,.5,.92):
                z_9=(va[0]+(va[1]-va[0])*f9)*L1;ne=np.abs(zs-z_9)<.022
                if ne.sum()<6: ne=np.abs(zs-z_9)<.06
                c9=rs[ne].mean(0) if ne.any() else np.zeros(3);ce.append(c9*.5);rr.append(np.percentile(np.linalg.norm(rs[ne]-c9*.5,axis=1),85) if ne.any() else .05)
            hq=(M=='hand')&(np.linalg.norm(V-b1,axis=1)<.12);hd=V[hq]-b1;hn=np.abs(hd@u1)<.014;rw=np.percentile(np.linalg.norm(hd[hn]-(hd[hn]@u1)[:,None]*u1,axis=1),90) if hn.sum()>8 else .034
            rr[2]=np.clip(rr[2],rw+.006,rw+.018);rr[0]=np.clip(rr[0],rr[2]*1.12,rr[2]*1.55);rr[1]=(rr[0]+rr[2])/2;ce=np.array(ce);tc=np.clip(tz,0,1)
            ro=np.linalg.norm(rad,axis=1);ri=np.linalg.norm(((V0[i]-a0)@R9.T)-zi[:,None]*u1,axis=1);base=np.interp(tc,np.linspace(0,1,9),[np.median(ri[np.abs((zi-zl)/(zh-zl)-f_)<.09]) if (np.abs((zi-zl)/(zh-zl)-f_)<.09).any() else np.median(ri) for f_ in np.linspace(0,1,9)])
            tgt=np.interp(tc,[.08,.5,.92],rr)+.004;V[al]=a1+nz_[:,None]*u1+np.stack([np.interp(tc,[.08,.5,.92],ce[:,k_]) for k_ in range(3)],1)+rad/np.maximum(ro,1e-6)[:,None]*(tgt+(ro-base))[:,None];renorm(al)
    for kind,i,al in GROUP:
        if kind in('pauldron','belt'): renorm(al)
    np.savez(OUT+'norm.npz',N=N)
if not LITE:
    for sd in 'lr':
        fj,kj=J['foot_'+sd],J['calf_'+sd];ax=lambda y_:fj+(kj-fj)*((y_-fj[1])/(kj[1]-fj[1]))[:,None]
        b9=(M=='boot')&(wt_[sd]>.3)&(V[:,1]>fj[1]+.012);k9=np.clip((V[b9,1]-fj[1]-.012)/.02,0,1)[:,None];a9=ax(V[b9,1]);V[b9]=a9+(V[b9]-a9)*(1-np.array([.24,0,.24])*k9)
        c9=(M=='cloth')&(wt_[sd]>.3)&(V[:,1]<kj[1]+.050);k9=np.clip((kj[1]+.050-V[c9,1])/.05,0,1)[:,None];a9=ax(V[c9,1]);V[c9]=a9+(V[c9]-a9)*(1-np.array([.10,0,.10])*k9)-np.array([0,.045,0])*k9
    PP=pose(V,p);D_=np.load(HI,allow_pickle=True);D_={k:D_[k] for k in D_.files};D_['D']=V-VR;np.savez(HI,**D_)
# ── 3. 원화 그림 입히기 ──
UP=2 if not LITE else 1;big=[]
art=im.copy().astype(np.uint8);allm=np.zeros((H,WW),bool)
for q_ in FG: allm|=q_[4]
er=cv2.erode(allm.astype(np.uint8),np.ones((3,3)))>0;ii=edt(~er,return_distances=False,return_indices=True);art=art[ii[0],ii[1]]
NP8='sl/taw/%s/neck.npz'%RC['id']
if os.path.exists(NP8) and any(k_=='collar' for k_,_,_ in GROUP):   # 목둘레에 그려진 금테는 지우고 바로 아래 강철을 이어 그린다(입체 금테와 두 겹으로 보이지 않게)
    z8=np.load(NP8);af=art.astype(float);g8=((af[...,0]>105)&(af[...,0]-af[...,2]>28))|(af.max(2)<62)
    for v_ in 'fb':
        m8=z8[v_]
        xs8=np.where(m8.any(0))[0];ys8=np.array([np.where(m8[:,x_])[0][-1] for x_ in xs8]);ln8=[]
        for x_,y_ in zip(xs8,ys8):
            e_9=y_+1;miss=0
            for k_ in range(y_+1,min(y_+46,H-8)):
                if g8[k_,x_]: e_9=k_;miss=0
                else:
                    miss+=1
                    if miss>5: break
            ln8.append(e_9-y_)
        ln8=np.array(ln8);md8=np.array([np.median(ln8[max(0,i_-25):i_+26]) for i_ in range(len(ln8))]);ln8=np.where(ln8>md8*1.5+3,md8+3,ln8).astype(int);cs8=[];gd8=[]   # 태양 빛줄기처럼 아래로 이어진 금은 건드리지 않는다
        for x_,y_,l_ in zip(xs8,ys8,ln8): w_8=slice(y_+l_+4,y_+l_+9);cs8.append(af[w_8,x_].mean(0));gd8.append(not g8[w_8,x_].any())
        gd8=np.array(gd8);cs8=np.array(cs8)
        if gd8.sum()>5:
            cs8=np.stack([np.interp(xs8,xs8[gd8],cs8[gd8][:,c_]) for c_ in range(3)],1)
            for x_,y_,l_,c_8 in zip(xs8,ys8,ln8,cs8):
                if l_>=4: art[y_+2:y_+l_+4,x_]=c_8.round()
    bl8=cv2.GaussianBlur(art,(0,0),2.0);mk8=np.zeros((H,WW),np.uint8)
    for v_ in 'fb': d8=cv2.dilate(z8[v_].astype(np.uint8),np.ones((75,1),np.uint8));mk8|=(d8&~z8[v_].astype(np.uint8))
    chg=(np.abs(art.astype(float)-af).max(2)>2);art=np.where((chg&(mk8>0))[...,None],bl8,art).astype(np.uint8)
a2=cv2.resize(art,None,fx=2,fy=2,interpolation=cv2.INTER_LANCZOS4);a2=np.clip(a2.astype(float)*1.5-cv2.GaussianBlur(a2,(0,0),2.2)*.5,0,255).astype(np.uint8);al9=np.full((H,WW),255,np.uint8);NP_='sl/taw/%s/neck.npz'%RC['id'];CUTN=os.path.exists(NP_) and any(k_=='collar' for k_,_,_ in GROUP)
if CUTN: ZN9=np.load(NP_);ZN9={v_:ZN9[v_] for v_ in 'fb'}
a9_=cv2.GaussianBlur(cv2.resize(al9,None,fx=2,fy=2,interpolation=cv2.INTER_LINEAR),(0,0),2.0);cv2.imwrite(OUT+'art.png',np.dstack([cv2.cvtColor(a2,cv2.COLOR_RGB2BGR),np.clip((a9_.astype(float)-127)*3+127,0,255).astype(np.uint8)]))
PG=C_.get('paint_gold',True);FA=F;F=F[(M[F[:,0]]!='gold')|CLEAN[F[:,0]]] if PG else F
nn=paint(None,PP);vn=np.zeros((n_,3));[np.add.at(vn,F[:,i],nn) for i in range(3)];vn/=np.linalg.norm(vn,axis=1)[:,None]+1e-9
# 면 방향이 뒤집힌 조각이 있어도 되게 저장된 법선의 부호를 쓴다
sgn=np.sign((vn*N).sum(1));sgn[sgn==0]=1;vn*=sgn[:,None]
ax9=(M=='cuirass');rd9=PP[:,[0,2]]-[0,J['spine_03'][2]];fl9=ax9&((vn[:,0]*rd9[:,0]+vn[:,2]*rd9[:,1])<-.02)&(np.abs(vn[:,1])<.8);vn[fl9]*=-1
LA=cv2.cvtColor(cv2.GaussianBlur(art,(0,0),.8),cv2.COLOR_RGB2LAB).astype(float);bgc9=np.median(np.concatenate([im[:12].reshape(-1,3),im[-12:].reshape(-1,3)]),0).astype(np.uint8);BGL=cv2.cvtColor(bgc9[None,None],cv2.COLOR_RGB2LAB)[0,0].astype(float);LI=cv2.cvtColor(im.astype(np.uint8),cv2.COLOR_RGB2LAB).astype(np.float32);BGM=(np.linalg.norm(LI-BGL,axis=2)<9);BGM=cv2.morphologyEx(BGM.astype(np.uint8),cv2.MORPH_OPEN,np.ones((7,7)));BGM=cv2.dilate(BGM,np.ones((9,9)));LB=cv2.cvtColor(BC[None].astype(np.uint8),cv2.COLOR_RGB2LAB)[0].astype(float)
uvw={};gd=np.zeros(n_);LS=cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float)
for view in 'fbrl':
    sub=None if view in 'fb' else ((PP[F][:,:,0].mean(1)>0)==(view=='l'));id_,q=raster(PP,view,sub);vis=visible(id_,q,nn,view)
    if view in 'rl': vis&=(PP[:,0]>0)==(view=='l')
    if view in 'rl':   # 옆 원화에서 (원화 속 손 둘레도 함께 막는다) 팔이 가린 자리는 몸통·치마에 입히지 않는다
        af_=np.isin(lab[F[:,0]],(1,2));am=cv2.dilate(((id_>=0)&af_[np.maximum(id_,0)]).astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(25,25)));am|=HAND;hx=am[q[:,1].round().astype(int).clip(0,H-1),q[:,0].round().astype(int).clip(0,WW-1)]>0;vis&=~(hx&(lab!=1)&(lab!=2));vis=noarm(view,sub,PP,nn,vis)
    face={'f':vn[:,2],'b':-vn[:,2],'l':vn[:,0],'r':-vn[:,0]}[view]
    if view in 'rl': inn=(lab==(3 if view=='l' else 4))&(face<0)&(V[:,1]<J['calf_l'][1]+.12)&~CLEAN;vis=vis|inn;face=np.where(inn,-face,face)
    s=smp(LA,q[:,0],q[:,1]);dc=np.hypot(s[:,1]-LB[:,1],s[:,2]-LB[:,2])
    sk=np.hypot(s[:,1]-LS[1],s[:,2]-LS[2])+np.abs(s[:,0]-LS[0])*.25;gd=np.maximum(gd,np.clip((s[:,2]-154)/10,0,1)*(sk>15)*vis*np.clip(face*2,0,1));nk_=J['neck_01'];NKR=(~head)&((lab==0)|(M=='cuirass'))&((~CLEAN)|COLP)&(np.hypot(PP[:,0]-nk_[0],PP[:,2]-nk_[2])<C_.get('neck_r',.215))&(PP[:,1]>nk_[1]-.10)
    if view in 'fb': vis=vis|(NKR&(face>-.4));face=np.where(NKR,np.maximum(face,.5*(face>-.4)),face)
    else: vis=vis&~NKR
    if view in 'fb': vis=vis|((M=='cuirass')&(face>.2))
    ok=np.clip((sk-13)/6,0,1)*np.where(np.isin(M,('boot','sole')),np.clip((40-dc)/8,0,1),1.)
    gold_=(s[:,2]>150)|(np.hypot(s[:,1]-128,s[:,2]-128)<15);near=np.zeros(n_,bool)
    for sd in 'lr': e_=J['lowerarm_'+sd]-J['upperarm_'+sd];near|=(wa[sd]>.3)&(((V-J['upperarm_'+sd])@e_)/(e_@e_)<.72)
    sd9=np.isin(M,('cloth','blue','tabard'))&(lab==0)&(PP[:,1]<J['pelvis'][1]+.12)&(np.abs(vn[:,2])<.62) if view in 'fb' else np.zeros(n_,bool)
    ok=np.where(sd9,ok*np.clip((sk-34)/8,0,1),ok)   # 치마 옆선: 곁에 늘어뜨린 손의 살색이 묻지 않게
    clo9=np.isin(M,('cloth','blue','tabard'));chr9=np.hypot(s[:,1]-128,s[:,2]-128)
    bgs=smp(BGM[...,None].astype(float),q[:,0],q[:,1])[:,0]>.3;ok=np.where(clo9&((bgs&(PP[:,1]<J['pelvis'][1]-.2))|(COLP&(s[:,0]>90)&(chr9<11))),0,ok)   # 천에 원화의 회색 배경·강철색이 묻지 않게
    if view in 'rl': ok=np.where(clo9&(lab==0)&(PP[:,1]<J['pelvis'][1]+.12),ok*np.clip((sk-34)/8,0,1),ok)
    ok=np.where(COLP&((s[:,2]>119)|(s[:,0]>118)),0,ok)
    ok=np.where(COLP,ok*np.clip((np.abs(vn[:,2])-.30)/.25,0,1),ok)   # 깃 옆면은 앞뒤 그림이 어깨 것을 집어 오는 자리라 민천으로
    ok=np.where((M=='cuirass')&(np.abs(PP[:,0])>.115)&(s[:,0]>196),0,ok)
    ok=np.where(np.isin(M,('cloth','blue'))&~COLP&((wa['l']>.3)|(wa['r']>.3))&(gold_|(s[:,2]>121)),0,ok);ok=ok*np.where(NKR,1.,np.clip((face-C_.get('graze',.22))/.20,0,1));uvw[view]=(q[:,:2]/[WW,H],np.clip(face,0,1)**1.5*vis*ok,np.where(vis&(face>.2),dc,np.nan))
mid9=np.where((lab==0)&~head,np.clip((np.abs(PP[:,0])-.012)/.035,0,1),1.)   # 등·가슴 한가운데는 왼·오른 옆그림이 갈리는 자리라 옆그림을 쓰지 않는다
for v_ in 'lr': uvw[v_]=(uvw[v_][0],uvw[v_][1]*mid9,uvw[v_][2])
fb=uvw['f'][1]>=uvw['b'][1];fbs=np.where(vn[:,2]>=0,True,False);use=np.where(np.maximum(uvw['f'][1],uvw['b'][1])>.01,fb,fbs);use=np.where(NKR,PP[:,2]>=nk_[2],use);A=np.where(use[:,None],uvw['f'][0],uvw['b'][0]);wf=np.maximum(uvw['f'][1],uvw['b'][1]);lr=PP[:,0]>0;Sd=np.where(lr[:,None],uvw['l'][0],uvw['r'][0]);ws=np.maximum(uvw['l'][1],uvw['r'][1])*C_.get('side',.8)*np.where(M=='cuirass',.45,1.)
t=wf/(wf+ws+1e-6);tot=np.clip((wf+ws)/.10,0,1)
# 면마다 앞/뒤 그림이 섞이면 그림이 가로질러 늘어난다 → 그런 면은 점을 나눠 한쪽으로 통일
def smooth(x):
    a=np.zeros(n_);c=np.zeros(n_)
    for i in range(3):
        for j in range(3): np.add.at(a,F[:,i],x[F[:,j]]);np.add.at(c,F[:,i],1)
    return np.where(c>0,a/np.maximum(c,1),x)
t=smooth(t);tot=np.minimum(smooth(tot),np.where(tot>.5,1,tot+.2))
if C_.get('relief',True):   # 원화의 금테 자리를 실제로 도톰하게
    gd=smooth(smooth(gd));V=V+N*(.0035*gd*~head*~CLEAN)[:,None]
def crisp(V,B,W):   # 팔꿈치·손목·무릎에서 섞이는 폭을 좁힌다
    B=B.astype(object).copy();W=W.copy()
    for sd in 'lr':
        for up,lo,jn,pv,wd_ in ((('upperarm','shoulder_h'),('lowerarm','forearm','elbow'),'lowerarm','upperarm',.020),(('lowerarm','forearm','elbow'),('hand','wrist'),'hand','lowerarm',.014),(('thigh','hip'),('calf','knee'),'calf','thigh',.026)):
            G=lambda ks:np.array([[b.endswith('_'+sd) and b.startswith(ks) for b in r_] for r_ in B]) if 0 else np.isin(B,[b for b in set(B.ravel()) if b.endswith('_'+sd) and b.startswith(ks)])
            gu,gl=G(up),G(lo);u,l=(W*gu).sum(1),(W*gl).sum(1);A_=u+l;d=(J[jn+'_'+sd]-J[pv+'_'+sd]);d/=np.linalg.norm(d);t=(V-J[jn+'_'+sd])@d;me=(A_>.5)&(u>.01)&(l>.01)|((A_>.5)&(np.abs(t)<.07))
            x=np.clip((t/wd_+1)/2,0,1);x=x*x*(3-2*x)
            for i in np.where(me)[0]:
                rest=[(b,w) for b,w,a,c in zip(B[i],W[i],gu[i],gl[i]) if not(a or c)];rest.sort(key=lambda z:-z[1]);rest=rest[:2];r0=max(0.,1-sum(w for _,w in rest));nb=[(pv+'_'+sd,r0*(1-x[i])),(jn+'_'+sd,r0*x[i])]+rest;nb+= [(pv+'_'+sd,0.)]*(4-len(nb))
                B[i]=[b for b,_ in nb];W[i]=[w for _,w in nb]
    return B.astype(str),W
def under(V):   # 팔보호대·손목 금테 속 소매는 그 안쪽으로 넣는다(뚫고 나오지 않게)
    V=V.copy()
    for kind,i,al in GROUP:
        if kind not in('vambrace','cuff'): continue
        sd='l' if V[al][:,0].mean()>0 else 'r';e=J['lowerarm_'+sd];h=J['hand_'+sd];L=np.linalg.norm(h-e);u=(h-e)/L;a=np.cross(u,[0,0,1.]);a/=np.linalg.norm(a);b=np.cross(u,a)
        P=V[al]-e;zp=P@u;cc=np.array([(P@a).mean(),(P@b).mean()]) ;q=np.where(np.isin(M,('cloth','blue','tabard'))&(wl[sd]>.3)&~CLEAN)[0];Q=V[q]-e;zq=Q@u;ne=(zq>zp.min()-.004)&(zq<zp.max()+.004);q=q[ne];Q=Q[ne];zq=zq[ne]
        if not len(q): continue
        xy=np.stack([Q@a,Q@b],1)-cc;r=np.linalg.norm(xy,axis=1);pxy=np.stack([P@a,P@b],1)-cc;pr=np.linalg.norm(pxy,axis=1);ang=lambda w,z:np.stack([np.cos(np.arctan2(w[:,1],w[:,0]))*.06,np.sin(np.arctan2(w[:,1],w[:,0]))*.06,z],1)
        rn=pr[cKDTree(ang(pxy,zp)).query(ang(xy,zq),k=min(8,len(pr)))[1]].min(1)-.005;k=np.minimum(1,np.maximum(rn,.012)/np.maximum(r,1e-5));d=xy*(k-1)[:,None];V[q]+=d[:,:1]*a+d[:,1:]*b
    return V
V=under(V)
if not LITE or C_.get('tuck_lite',True):   # 바지는 무릎판·정강이 안쪽으로(겹쳐 비집고 나오지 않게)
    st9=np.where((M=='steel')&~CLEAN&(V[:,1]<J['pelvis'][1]-.1))[0];cl9=np.where((M=='cloth')&(lab>=3)&(V[:,1]<J['pelvis'][1]-.25))[0]
    if len(st9)>20 and len(cl9):
        for _ in range(3):
            d9,i9=cKDTree(V[st9]).query(V[cl9],k=4);pn9=V[st9][i9];nn9_=np.zeros_like(pn9)
            for sd,lb in (('l',3),('r',4)):
                me=lab[cl9]==lb;kn,an=J['calf_'+sd],J['foot_'+sd];ax9=(an-kn)/np.linalg.norm(an-kn);q9=pn9[me]-kn;nn9_[me]=q9-(q9@ax9)[...,None]*ax9
            nn9_/=np.linalg.norm(nn9_,axis=2)[...,None]+1e-9;pen=(((V[cl9][:,None]-pn9)*nn9_).sum(2)+C_.get('tuck',.007));pen=np.where(d9<.045,pen,0).max(1);V[cl9]-=nn9_[:,0]*np.clip(pen,0,.03)[:,None]
KILL=np.zeros(n_,bool)   # 마지막 금테 밖으로 나온 소매 끝은 버린다(찢긴 조각 방지). 손목은 손 모델이 잇는다
for sd in 'lr':
    e=J['lowerarm_'+sd];h=J['hand_'+sd];u=(h-e)/np.linalg.norm(h-e);z_=[((V[al]-e)@u).max() for kind,i,al in GROUP if kind in('vambrace','cuff') and np.linalg.norm(V[al].mean(0)-(e+h)/2)<.25]
    if z_: KILL|=np.isin(M,('cloth','blue','tabard'))&(wl[sd]>.3)&~CLEAN&(((V-e)@u)>max(z_)-.006)
if C_.get('crisp',True): B,W=crisp(V,B,W)
for kind,i,al in GROUP:   # 손목 금테는 팔에 단단히: 손을 꺾어도 금테는 휘지 않는다
    if kind=='cuff': B[al]='lowerarm_l' if V[al][:,0].mean()>0 else 'lowerarm_r';W[al]=0;W[al,0]=1.
if LITE:   # 한 장 그림용: 원화에 없는(가려진) 점은 표시해 두고 그 면은 쓰지 않는다
    Sd=np.where((ws>.012)[:,None],Sd,-1.)
    for v_ in 'fb': uvw[v_]=(np.where((uvw[v_][1]>.012)[:,None],uvw[v_][0],-1.),)+uvw[v_][1:]
hn9=np.where(np.isin(M,('hair','lock')))[0]
if len(hn9): N[hn9,1]=np.where(N[hn9,1]<0,N[hn9,1]*C_.get('hair_dark',.35),N[hn9,1]);N[hn9]/=np.linalg.norm(N[hn9],axis=1)[:,None]   # 아래를 보는 머리카락이 새까매지지 않게
ncov=[];o={}
for m_ in ('cuirass','steel'):   # 접힌 면의 뒤집힌 빛 방향을 둘레에 맞춘다(어두운 조각 방지)
    c9=np.where((M==m_)&~CLEAN)[0]
    if len(c9)<20: continue
    fo=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);fm_=(M[F[:,0]]==m_)&~CLEAN[F[:,0]];fc=V[F[fm_]].mean(1);ar=np.linalg.norm(fo[fm_],axis=1);fn=fo[fm_]/(ar[:,None]+1e-12);sg=np.sign((fn*N[F[fm_]].mean(1)).sum(1));fn=fn*np.where(sg==0,1,sg)[:,None]
    nb9=cKDTree(fc).query_ball_point(V[c9],.030 if m_=='cuirass' else .012)
    for i_,q_ in zip(c9,nb9):
        if len(q_)<4: continue
        a_=(fn[q_]*ar[q_][:,None]).sum(0);a_/=np.linalg.norm(a_)+1e-9
        if a_@N[i_]<.72: N[i_]=a_
for m,sl in SL.items():
    q=D[m]
    CL_=CLEAN if LITE else CLEAN&~COLP   # 가벼운 모델의 깃은 점이 적어 그림을 나눠 붙이면 찢어진다 → 통짜
    if CL_[sl].any():   # 깨끗한 부품은 제 재질로
        f=np.array(q['i'],int).reshape(-1,3);cm=CL_[sl][f[:,0]];use_=np.unique(f[cm]);mp_=-np.ones(sl.stop-sl.start,int);mp_[use_]=np.arange(len(use_));gk=use_+sl.start;R_=lambda k_,d:np.array(q[k_],float).reshape(-1,d)[use_].round(5).ravel().tolist()
        nn3=N
        o[m]=dict(v=V[gk].round(5).ravel().tolist(),n=nn3[gk].round(4).ravel().tolist(),u=R_('u',2),u2=R_('u2',2),c=R_('c',3),i=mp_[f[cm]].ravel().tolist(),b=B[gk].ravel().tolist(),w=W[gk].round(4).ravel().tolist());q=dict(q);q['i']=f[~cm].ravel().tolist()
        if not (~cm).any(): continue
    if m=='gold' and C_.get('paint_gold',True): continue   # 금테는 원화 그림이 대신한다
    if m=='face':   # 깃 속에 묻히는 목 아래는 살 대신 안감으로
        f=np.array(q['i'],int).reshape(-1,3);yy=V[sl][:,1];fr_=np.clip((V[sl][:,2]-J['neck_01'][2]-.02)/.05,0,1);th_=J['neck_01'][1]+C_.get('neck',.030)-C_.get('neck_front',.072)*fr_;V[sl,1]=np.where(np.abs(yy-th_)<.010,th_,yy);yy=V[sl][:,1];up=(yy[f]>=th_[f]-1e-6).all(1);q['i']=f[up].ravel().tolist();vl=V[sl].copy();nk=J['neck_01'];dn=np.clip((nk[1]+.005-vl[:,1])/.03,0,1)[:,None];vl=vl+(np.array([nk[0],0,nk[2]])-vl)*[1,0,1]*.16*dn;o['cloth#']={**q,'v':vl.round(5).ravel().tolist(),'i':f[(~up)&(np.hypot(vl[f][:,:,0]-nk[0],vl[f][:,:,2]-nk[2]).max(1)<C_.get('lining',.078))&(vl[f][:,:,2].min(1)>nk[2]-.01)].ravel().tolist(),'c':[.8]*(3*len(yy))}
    if m in KEEP:
        q['v']=V[sl].round(5).ravel().tolist();q['n']=N[sl].round(4).ravel().tolist();q['b']=B[sl].ravel().tolist();q['w']=W[sl].round(4).ravel().tolist();o[m]=q;continue
    f=np.array(q['i'],int).reshape(-1,3);g=f+sl.start
    if m=='cuirass':   # 목둘레 안쪽에서 그림이 없는 면은 버린다(깃·안감이 보인다)
        if CUTN: hid=np.zeros(len(g),bool)   # 아래에서 선대로 잘라낸다
        else: hid=NKR[g].all(1)&(tot[g].min(1)<.35)
        f=f[~hid];g=g[~hid]
        if len(g):   # 오려내고 남은 부스러기 조각은 버린다
            _,c9=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[wd_[g[:,0]],wd_[g[:,1]]],np.r_[wd_[g[:,1]],wd_[g[:,2]]])),shape=(wd_.max()+1,)*2),directed=False);c9=c9[wd_[g[:,0]]];n9_=np.bincount(c9);ok9=(n9_[c9]>=3)|(V[g].mean(1)[:,1]<J['neck_01'][1]-.13);f=f[ok9];g=g[ok9]
    kl=KILL[g].any(1);f=f[~kl];g=g[~kl]
    if len(g)>20:   # 접히면서 앞뒤가 뒤집힌 면은 바로 세운다(안쪽 면으로 어둡게 칠해지는 것 방지)
        w9=(np.cross(V[g[:,1]]-V[g[:,0]],V[g[:,2]]-V[g[:,0]])*N[g].mean(1)).sum(1);mj=np.sign(w9.sum());fl9=w9*mj<0;f=np.where(fl9[:,None],f[:,::-1],f);g=f+sl.start
    maj=use[g].sum(1)>=2;k0=sl.start;nv=sl.stop-sl.start
    idx=np.concatenate([np.arange(nv),np.arange(nv)]);f2=np.where(maj[:,None],f,f+nv);usd,inv=np.unique(f2,return_inverse=True);f3=inv.reshape(-1,3);src=usd%nv;fr=usd<nv;G=src+k0
    a=np.where(fr[:,None],uvw['f'][0][G],uvw['b'][0][G]);same=use[G]==fr;tt=np.where(same,t[G],t[G]*.15)
    c=np.array(q['c'],float).reshape(-1,3)[src];qb=B[sl][src];qw=W[sl][src]
    o[m+'@']=dict(v=V[G].round(5).ravel().tolist(),n=N[G].round(4).ravel().tolist(),u=a.round(5).ravel().tolist(),u2=Sd[G].round(5).ravel().tolist(),c=np.stack([tt,np.clip(c[:,1],0,1.25),tot[G]],1).round(3).ravel().tolist(),i=f3.ravel().tolist(),b=qb.ravel().tolist(),w=qw.round(4).ravel().tolist());ncov.append((tot[G].mean(),len(G)))
if 'cloth#' in o and C_.get('gusset',True):   # 겨드랑이 안감: 팔을 어떻게 움직여도 속이 비어 보이지 않게
    q9=o['cloth#'];na,nb=(5,8) if LITE else (9,16);th=np.linspace(0,np.pi,na);ph9=np.linspace(0,2*np.pi,nb,endpoint=False);S9=np.array([[np.sin(a)*np.cos(b),np.cos(a),np.sin(a)*np.sin(b)] for a in th for b in ph9]);f9=[]
    for a in range(na-1):
        for b in range(nb): p_,q_,r_,s_=a*nb+b,a*nb+(b+1)%nb,(a+1)*nb+b,(a+1)*nb+(b+1)%nb;f9+=[[p_,q_,s_],[p_,s_,r_]]
    f9=np.array(f9);g9=np.cross(S9[f9[:,1]]-S9[f9[:,0]],S9[f9[:,2]]-S9[f9[:,0]]);f9=f9 if (g9*S9[f9].mean(1)).sum()<0 else f9[:,::-1];nw9=W.shape[1]
    for sd,g in (('l',1),('r',-1)):
        ud=J['lowerarm_'+sd]-J['upperarm_'+sd];ud=ud/np.linalg.norm(ud);us=np.cross(ud,[0,0,1.]);us/=np.linalg.norm(us);uf=np.cross(us,ud);near9=(M=='cloth')&(wa[sd]>.5)&(np.abs((V-J['upperarm_'+sd])@ud-.10)<.03);rr9=np.linalg.norm((V[near9]-J['upperarm_'+sd])-((V[near9]-J['upperarm_'+sd])@ud)[:,None]*ud,axis=1);rg=float(np.clip(np.percentile(rr9,50) if near9.sum()>8 else .062,.045,.08))*C_.get('gusset_r',.97);j9=J['upperarm_'+sd]+ud*.050;v9=j9+S9[:,[1]]*ud*.085+S9[:,[0]]*us*rg+S9[:,[2]]*uf*rg*.95;pi9=np.where(CLEAN&np.isin(M,('steel','gold'))&(np.linalg.norm(V-J['upperarm_'+sd],axis=1)<.22))[0]
        if len(pi9)>20:   # 안감이 어깨판을 뚫지 않게 판 안쪽으로 밀어 넣는다
            for _ in range(4):
                h9=pi9[cKDTree(V[pi9]).query(v9,k=3)[1]];c_9=V[pi9].mean(0)-[0,.05,0]
                for t9_ in range(3):
                    q_9=V[h9[:,t9_]];o_9=q_9-c_9;o_9/=np.linalg.norm(o_9,axis=1)[:,None];ov=((v9-q_9)*o_9).sum(1)+.010;nr9=np.linalg.norm(v9-q_9,axis=1)<.05;v9=v9-o_9*(np.clip(ov,0,.03)*nr9)[:,None]
        k0=len(q9['v'])//3;nn=len(v9);b9=np.full((nn,nw9),'upperarm_'+sd,dtype=B.dtype if B.dtype.itemsize>=48 else '<U16');w9_=np.zeros((nn,nw9));w9_[:,0]=.8;w9_[:,1]=.2;b9[:,1]='clavicle_'+sd
        for k_,x_ in (('v',v9.round(5)),('n',(S9[:,[1]]*ud+S9[:,[0]]*us+S9[:,[2]]*uf).round(4)),('u',np.zeros((nn,2))),('u2',np.zeros((nn,2))),('c',np.full((nn,3),.8)),('i',f9+k0),('b',b9),('w',w9_)): q9[k_]=list(q9[k_])+np.asarray(x_).ravel().tolist()
json.dump(dict(y1=int(y1),sc=float(SC),yb=float(YB),cf=float(cf),cb=float(cb),cs=float(CS),body=RC['art']['body'],pose=[float(x) for x in ph[:4]]),open(OUT+'view.json','w'));json.dump(o,open(OUT+'armor.json','w'));json.dump({k:np.asarray(v).tolist() for k,v in J.items()},open(OUT+'joints.json','w'))
NPR='sl/taw/%s/neck.npz'%RC['id']
if CUTN and 'PHR' in np.load(NPR).files:   # 갑옷을 목둘레 선대로 매끈하게 자른다(면을 쪼갠다)
    z9=np.load(NPR);NC,TH9,PHR9,YP9=z9['NC'],z9['TH'],z9['PHR'],z9['YP'];per=lambda a,y:np.interp(a%(2*np.pi),np.r_[TH9,2*np.pi],np.r_[y,y[0]])
    q=o['cuirass@'];A_={k_:np.array(q[k_],float).reshape(-1,d_) for k_,d_ in (('v',3),('n',3),('u',2),('u2',2),('c',3))};bb=np.array(q['b']).reshape(len(A_['v']),-1);ww=np.array(q['w'],float).reshape(len(A_['v']),-1);f=np.array(q['i']).reshape(-1,3);a_,b_=sph(A_['v'],NC);fv=b_-per(a_,PHR9);ins=fv>0;new=[];app={k_:[] for k_ in A_};ab=[];aw=[];mem={};base=len(fv)
    def mid(i,j):
        k=(min(i,j),max(i,j))
        if k not in mem:
            t=fv[k[0]]/(fv[k[0]]-fv[k[1]]);mem[k]=base+len(mem)
            for k_ in A_: x=A_[k_][k[0]]*(1-t)+A_[k_][k[1]]*t;app[k_].append(x)
            e=k[0] if t<.5 else k[1];ab.append(bb[e]);aw.append(ww[e])
        return mem[k]
    for t3 in f:
        m3=ins[t3];n3=m3.sum()
        if n3==3: continue
        if n3==0: new.append(t3);continue
        k=int(np.where(m3==(n3==1))[0][0]);a,b,c=t3[k],t3[(k+1)%3],t3[(k+2)%3];p1,p2=mid(a,b),mid(a,c)
        if n3==1: new+=[[p1,b,c],[p1,c,p2]]
        else: new.append([a,p1,p2])
    if mem:
        for k_ in A_: A_[k_]=np.concatenate([A_[k_],np.array(app[k_])])
        bb=np.concatenate([bb,np.array(ab)]);ww=np.concatenate([ww,np.array(aw)])
    # 밑판 띠
    st=3 if LITE else 1;Y=YP9[:,::st];na,nb,_=Y.shape;gf=[]
    for a in range(na-1):
        for b in range(nb): p_,q_,r_,s_=a*nb+b,a*nb+(b+1)%nb,(a+1)*nb+b,(a+1)*nb+(b+1)%nb;gf+=[[p_,q_,s_],[p_,s_,r_]]
    gf=np.array(gf);yv=Y.reshape(-1,3);fn=np.cross(yv[gf[:,1]]-yv[gf[:,0]],yv[gf[:,2]]-yv[gf[:,0]]);yn=np.zeros_like(yv);[np.add.at(yn,gf[:,i],fn) for i in range(3)];yn/=np.linalg.norm(yn,axis=1)[:,None]+1e-9
    if (yn*(yv-NC)).sum()<0: yn=-yn
    fn2=(np.cross(yv[gf[:,1]]-yv[gf[:,0]],yv[gf[:,2]]-yv[gf[:,0]])*yn[gf].mean(1)).sum(1);cfn=np.array(new);sg=np.sign((np.cross(A_['v'][cfn[:,1]]-A_['v'][cfn[:,0]],A_['v'][cfn[:,2]]-A_['v'][cfn[:,0]])*A_['n'][cfn].mean(1)).sum());gf=np.where((fn2*sg<0)[:,None],gf[:,::-1],gf);cu=np.where(M=='cuirass')[0];ix=cu[cKDTree(V[cu]).query(yv)[1]];k0=len(A_['v']);ny=len(yv)
    for k_,x in (('v',yv),('n',yn),('u',np.zeros((ny,2))),('u2',np.zeros((ny,2))),('c',np.tile([1.,1.,0.],(ny,1)))): A_[k_]=np.concatenate([A_[k_],x])
    bb=np.concatenate([bb,B[ix]]);ww=np.concatenate([ww,W[ix]]);f=np.concatenate([cfn,gf+k0]);us9,iv=np.unique(f,return_inverse=True);f=iv.reshape(-1,3)
    for k_ in A_: q[k_]=A_[k_][us9].round(5).ravel().tolist()
    q['b']=bb[us9].ravel().tolist();q['w']=ww[us9].round(4).ravel().tolist();q['i']=f.ravel().tolist()
if CUTN and 'RG' in np.load(NPR).files:
    z9=np.load(NPR);RG,RN=z9['RG'],z9['RN'];st=3 if LITE else 1;RN=gaussian_filter1d(RN,6,axis=0,mode='wrap');RN=RN/np.linalg.norm(RN,axis=1)[:,None];RG,RN=RG[::st],RN[::st];nr=len(RG);T9=np.roll(RG,-1,0)-np.roll(RG,1,0);T9/=np.linalg.norm(T9,axis=1)[:,None];B9=np.cross(T9,RN);ns=5 if LITE else 9;an=np.linspace(0,2*np.pi,ns,endpoint=False);w9,h9=(z9['TW'][::st]*.56)[:,None,None],.0052
    vr=RG[:,None]+B9[:,None]*np.cos(an)[None,:,None]*w9+RN[:,None]*(np.sin(an)*h9)[None,:,None];nr_=B9[:,None]*np.cos(an)[None,:,None]/w9+RN[:,None]*(np.sin(an)/h9)[None,:,None];nr_/=np.linalg.norm(nr_,axis=2)[...,None];fr=[]
    for a_ in range(nr):
        for b_ in range(ns): p_,q_,r_,s_=a_*ns+b_,a_*ns+(b_+1)%ns,((a_+1)%nr)*ns+b_,((a_+1)%nr)*ns+(b_+1)%ns;fr+=[[p_,q_,s_],[p_,s_,r_]]
    fr=np.array(fr);vr=vr.reshape(-1,3);nr_=nr_.reshape(-1,3);g9=np.cross(vr[fr[:,1]]-vr[fr[:,0]],vr[fr[:,2]]-vr[fr[:,0]])
    fr=np.where(((g9*nr_[fr].mean(1)).sum(1)>0)[:,None],fr[:,::-1],fr)
    cu=np.where(M=='cuirass')[0];ix=cu[cKDTree(V[cu]).query(vr)[1]];G9=o.setdefault('gold',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(G9['v'])//3;G9['v']+=vr.round(5).ravel().tolist();G9['n']+=nr_.round(4).ravel().tolist();G9['u']+=(np.stack([np.repeat(np.arange(nr)*.1,ns),np.tile(an*.05,nr)],1)).round(4).ravel().tolist();G9['u2']+=[0.]*(2*len(vr));G9['c']+=[.96]*(3*len(vr));G9['i']+=(fr+k0).ravel().tolist();G9['b']+=B[ix].ravel().tolist();G9['w']+=W[ix].round(4).ravel().tolist()
json.dump(o,open(OUT+'armor.json','w'))
info['cast']={}
for m in SL:
    if m in KEEP: continue
    i=np.arange(n_)[SL[m]];i=i[tot[i]>.6]
    if len(i)>20: pxl=smp(art.astype(float),A[i,0]*WW,A[i,1]*H);info['cast'][m]=np.median(pxl,0).round().astype(int).tolist()
if 'blue' in info['cast']: info['pal']['cloth']=[int(min(255,c_*k9)) for c_,k9 in zip(info['cast']['blue'],(1.45,1.45,1.85))]
sk9=np.isin(M,('cloth','tabard','blue'))&(lab!=1)&(lab!=2)&~CLEAN;yb9=J['pelvis'][1]-.62;pr9=[]
for k_ in range(18):   # 치마 굵기표: 늘어뜨린 손이 치마 속으로 들어가지 않게 동작 가공이 쓴다
    q9=V[sk9&(np.abs(V[:,1]-(yb9+k_*.05))<.03)];pr9.append([round(float(np.percentile(np.abs(q9[:,0]),98)),4),round(float(np.percentile(q9[:,2],1)),4),round(float(np.percentile(q9[:,2],99)),4)] if len(q9)>8 else [0.,0.,0.])
info['skirt']=dict(y0=round(float(yb9),4),dy=.05,w=pr9)
json.dump(info,open(OUT+'info.json','w'),ensure_ascii=False)
cov=sum(a*b for a,b in ncov)/sum(b for a,b in ncov);print('원화 그림이 덮은 비율 %.0f%%'%(cov*100))
RC['score']={**RC.get('score',{}),'원화_겹침':[round(float(x),3) for x in hist[-1]],'원화_덮음':round(float(cov),3)}
if not LITE: json.dump(RC,open(REC,'w'),ensure_ascii=False,indent=1)
import bodytype,fit as FT
BT=os.environ.get('BODY') or RC.get('body_type','자동');bt=dict(bodytype.TYPES.get(BT,{}))
if bt:
    hgt=bt.pop('height',1.);f_={**FT.D0,**bt};Jb={k:np.array([v[0],-v[2],v[1]]) for k,v in ((k,np.asarray(v)) for k,v in J.items())};FT.Z0=Jb['pelvis'][2]-.02;FT.Z1=Jb['upperarm_l'][2];FT.ZN=Jb['neck_01'][2];FT.ZB=(Jb['pelvis'][2]+Jb['spine_03'][2])/2
    for q in o.values():
        v=np.array(q['v'],float).reshape(-1,3);b=np.array(q['b']).reshape(-1,4);w=np.array(q['w'],float).reshape(-1,4);CK={'cape':'spine_03','tab_f':'pelvis','tab_b':'pelvis'};g={}
        for i in range(4):
            for k_ in np.unique(b[:,i]): x=np.where(b[:,i]==k_,w[:,i],0);kk=CK.get(k_.rsplit('_',1)[0],k_);g[kk]=g.get(kk,0)+x
        u=FT.warp(np.stack([v[:,0],-v[:,2],v[:,1]],1),g,Jb,f_);q['v']=np.stack([u[:,0],u[:,2],-u[:,1]],1).round(5).ravel().tolist()
    J2=FT.joints(Jb,f_);yl=np.array([x for q in o.values() for x in q['v'][1::3]]);info['rc'].setdefault('fit',{})['scale']=round(float(RC.get('height',1.84)*hgt/(yl.max()-yl.min())),3);json.dump(o,open(OUT+'armor.json','w'));json.dump({k:[float(v[0]),float(v[2]),-float(v[1])] for k,v in J2.items()},open(OUT+'joints.json','w'));json.dump(info,open(OUT+'info.json','w'),ensure_ascii=False);print('체형:',BT)
# ── 4. 스스로 채점: 원화와 같은 각도로 그려 부위마다 윤곽과 색을 견준다 ──
def tex(view,id_,q):   # 입힌 결과를 점마다 계산해 그린다(면 안에서 그림 좌표를 이어 붙임)
    o=np.tile(BGc,(H,WW,1)).astype(float);yy,xx=np.where(id_>=0);f=F[id_[yy,xx]];a,b,c=(q[f[:,i],:2] for i in range(3));P_=np.stack([xx,yy],1);d=(b[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,1]-c[:,1]);d=np.where(np.abs(d)<1e-6,1e-6,d);l1=((b[:,1]-c[:,1])*(P_[:,0]-c[:,0])+(c[:,0]-b[:,0])*(P_[:,1]-c[:,1]))/d;l2=((c[:,1]-a[:,1])*(P_[:,0]-c[:,0])+(a[:,0]-c[:,0])*(P_[:,1]-c[:,1]))/d;L=np.clip(np.stack([l1,l2,1-l1-l2],1),0,1);L/=L.sum(1)[:,None]
    mx=lambda X:(X[f]*L[...,None]).sum(1) if X.ndim==2 else (X[f]*L).sum(1);ua,us=mx(A),mx(Sd);tt,tv=mx(t),mx(tot);st=lambda x,a,b:(lambda z:z*z*(3-2*z))(np.clip((x-a)/(b-a),0,1));k_=st(tt,.4,.6)[:,None];C=smp(art.astype(float),us[:,0]*WW,us[:,1]*H)*(1-k_)+smp(art.astype(float),ua[:,0]*WW,ua[:,1]*H)*k_;base=np.array([info['cast'].get(m,COL.get(m,(120,120,120))) for m in M],float);w_=st(tv,.25,.75)[:,None];C=C*w_+base[f[:,0]]*(1-w_);o[yy,xx]=C;return o.clip(0,255).astype(np.uint8)
def skinm(view):
    z=(np.hypot(LA[...,1]-LS[1],LA[...,2]-LS[2])<22)&masks[view];z[:int(y0+.36*(y1-y0))]=False;z[int(y0+.66*(y1-y0)):]=False;return z
PARTS=(('머리',0,.145),('어깨·가슴',.145,.36),('허리·팔',.36,.47),('치마·손',.47,.60),('무릎',.60,.78),('정강이·발',.78,1.01));S_={};sheet=[]
VIEW=(('앞','f'),('옆','r'),('뒤','b'));ALL={}
for nm,view in VIEW:
    sub=None if view!='r' else (PP[F][:,:,0].mean(1)<=0);id_,q=raster(PP,view,sub);a=tex(view,id_,q);m1=id_>=0;m2=masks[view];b=artv(m2);la,lb=(cv2.cvtColor(cv2.GaussianBlur(z_,(0,0),1.5),cv2.COLOR_RGB2LAB).astype(float) for z_ in (a,b));de=np.linalg.norm((la-lb)*[.6,1,1],axis=2)
    hm=skinm(view)|((id_>=0)&(M[F[np.maximum(id_,0),0]]=='hand'));hm=cv2.dilate(hm.astype(np.uint8),np.ones((7,7)))>0;m1=m1&~hm;m2s=m2&~hm
    for n,u0,u1 in PARTS:
        r0,r1=int(y0+u0*(y1-y0)),int(y0+u1*(y1-y0));x,y=m1[r0:r1],m2s[r0:r1];both=x&y;io=both.sum()/max((x|y).sum(),1);skn=np.isin(M[F[np.maximum(id_[r0:r1],0),0]],KEEP);bb=both&~skn;co=np.exp(-de[r0:r1][bb].mean()/22) if bb.sum()>200 else None;S_.setdefault(n,{})[nm]=[round(float(io),3),round(float(co),3) if co is not None else None]
    x0,x1=np.where(m2.any(0))[0][[0,-1]];x0,x1=max(x0-20,0),min(x1+20,WW);sheet+=[b[:,x0:x1],a[:,x0:x1],cv2.applyColorMap(np.clip(de*3*(m1|m2),0,255).astype(np.uint8),cv2.COLORMAP_INFERNO)[:,x0:x1,::-1]]
sc_={n:round(100*float(np.mean([np.mean([w for w in v if w is not None]) for v in d.values()])),1) for n,d in S_.items()};sc_['전체']=round(float(np.mean(list(sc_.values()))),1);low=min((n for n in sc_ if n!='전체'),key=lambda n:sc_[n])
print('닮음 점수:',sc_,'| 가장 약한 곳:',low,S_[low])
cv2.imwrite(OUT+'cast.png',cv2.cvtColor(np.hstack(sheet),cv2.COLOR_RGB2BGR))
if not LITE:
    RC['score']['닮음']=sc_;RC['score']['자세히']=S_;json.dump(RC,open(REC,'w'),ensure_ascii=False,indent=1)

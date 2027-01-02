# 원화 입히기: 완성한 모델을 원화와 같은 자세로 세워 겹치고, 어긋난 만큼 모양을 당긴 뒤, 원화 그림을 앞·옆·뒤에서 그대로 입힌다
# 쓰는 법: python3 cast.py <설정.json> [--lite]   (make.py 다음에)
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
SCL=RC['art'].get('side_clear');DXA=0;IM0=im.copy()
if SCL and os.path.exists(SCL):   # 팔 없는 옆 그림: 몸통·치마는 이 그림으로, 팔은 원래 옆 그림으로 칠한다(원래 옆 그림은 오른쪽에 덧붙여 둔다)
    cl_=cv2.cvtColor(cv2.imread(SCL),cv2.COLOR_BGR2RGB);assert cl_.shape==im.shape,'팔 없는 옆 그림 크기가 다름';f2=plug(sheets.split(cl_)[0][1]);xa_,xb_=max(FG[0][2]+2,FG[1][0]-30),min(FG[2][0]-2,FG[1][2]+30);crop_=im[:,xa_:xb_].copy();im=im.copy();im[:,xa_:xb_]=cl_[:,xa_:xb_];ms_=f2[4].copy();ms_[:,:xa_]=False;ms_[:,xb_:]=False
    arm_=FG[1][4][:,xa_:xb_].copy();FG[1]=(*FG[1][:4],ms_);DXA=WW-xa_;im=np.hstack([im,crop_]);IM0=np.hstack([IM0,crop_]);WW=im.shape[1];FG=[(*q[:4],np.hstack([q[4],np.zeros((H,WW-q[4].shape[1]),bool)])) for q in FG];ARMK=np.hstack([np.zeros((H,WW-arm_.shape[1]),bool),arm_]);print('팔 없는 옆 그림 사용')
else: SCL=None;ARMK=np.zeros((H,WW),bool)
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
if not LITE and (M=='eye').any():   # 윤곽은 머리숱에 속는다: 눈 높이·눈 사이를 몸 원화에서 재서 크게 어긋난 머리만 바로잡는다(목·깃을 자르기 전에 해야 턱이 안 잘린다)
    try:
        HT=y1-y0;r9=slice(max(y0-4,0),y0+int(.20*HT));w9=int(.085*HT);S9=6;a9=cv2.resize(im[r9,int(cf)-w9:int(cf)+w9].astype(np.uint8),None,fx=S9,fy=S9,interpolation=cv2.INTER_CUBIC);f9=cv2.resize(FG[0][4][r9,int(cf)-w9:int(cf)+w9].astype(np.uint8),None,fx=S9,fy=S9)>0;e9,l9,g9,_=sheets.eyes(a9,f9);yt9=YB+(y1-(r9.start+e9/S9))/SC
        for _ in range(2):
            ey=headfit(V,p)[M=='eye'];ke=(g9-l9)/S9/((ey[ey[:,0]>0][:,0].mean()-ey[ey[:,0]<0][:,0].mean())*FR*SC);dy9=yt9-ey[:,1].mean()
            if _==0: print('눈으로 확인: 눈 사이 %.2f배, 높이 %+.0fmm'%(ke,dy9*1000));far9=abs(dy9)>.012 or not .9<ke<1.12
            if not far9 or not .75<ke<1.3: break
            p=p.copy();p[4]=np.clip(p[4]*ke**(.6 if _==0 else 0),.8,1.15);p[6]+=float(np.clip(yt9-headfit(V,p)[M=='eye'][:,1].mean(),-.05,.05))
    except Exception as x9: print('눈 확인 건너뜀',x9)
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
RIMF=rim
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
BROW_=None;CORSET=False;GROUP=[];CLEAN=np.zeros(n_,bool)   # 깨끗한 부품: 판과 금테를 한 덩어리로 움직이고 그림 대신 제 재질을 쓴다
if C_.get('clean',True):
    nk=J['neck_01'];CPg=[np.where((cp==c)&np.isin(M,('gold','leather2')))[0] for c in np.unique(cp[np.isin(M,('gold','leather2'))])]
    for i in PIECE:
        c=V[i].mean(0);kind=None
        if np.hypot(c[0]-nk[0],c[2]-nk[2])<.06 and abs(c[1]-nk[1])<.11 and M[i[0]] in ('blue','cloth','steel'): kind='collar'
        elif M[i[0]]=='steel' and np.ptp(V[i],0).max()>.12 and min(np.linalg.norm(c-J['upperarm_'+sd]) for sd in 'lr')<.11: kind='pauldron'
        elif M[i[0]] in ('leather','leather2','steel') and min(np.linalg.norm(c-(J['lowerarm_'+sd]+J['hand_'+sd])/2) for sd in 'lr')<.10 and np.ptp(V[i],0).max()>.08: kind='vambrace'
        elif M[i[0]]=='leather' and np.ptp(V[i],0)[0]>.2 and np.ptp(V[i],0)[1]<.12: kind='belt'
        if kind=='pauldron' and not C_.get('clean_pauldron',False): kind=None   # 원화 그림을 입히는 어깨판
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
LAS=LA0 if not SCL else cv2.cvtColor(cv2.GaussianBlur(IM0,(0,0),.8),cv2.COLOR_RGB2LAB).astype(float)
_s=np.hypot(LAS[...,1]-float(cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0,1]),LAS[...,2]-float(cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0,2]))<20;_s[:,:FG[1][0]]=False;_s[:,FG[1][2]:]=False;_s&=(FG[1][4]|bool(SCL));_s[:int(y0+.30*(y1-y0))]=False;_s[int(y0+.68*(y1-y0)):]=False;_s=cv2.morphologyEx(_s.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5)));n__,l__,st__,_=cv2.connectedComponentsWithStats(_s);HAND=np.zeros((H,WW),np.uint8)
for i in range(1,n__):
    if st__[i,4]>.002*(y1-y0)**2: HAND|=(l__==i).astype(np.uint8)
HAND0=HAND.copy()
if SCL: HAND[:]=0
if HAND.any():
    hy,hx_=np.where(HAND>0);hc9=np.array([hx_.mean(),hy.min()+.25*np.ptp(hy)]);sj=J['upperarm_r'];sp9=np.array([CS+sj[2]*FR*SC,y1-(sj[1]-YB)*SC]);cv2.line(HAND,tuple(int(x) for x in sp9+[0,.05*(y1-y0)]),tuple(int(x) for x in hc9),1,int(.050*(y1-y0)))
HAND=cv2.dilate(HAND,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(41,41)))
RB9=0 if SCL else H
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
    rb=rt+int(np.argmax(hwid[rt:rt+int(.09*h)]>wc*1.38)) or rt+int(.035*h);wt_0=hwid[rt+2:rt+5].mean();m=masks['r'];row=[np.where(m[y0+rt+d_])[0] for d_ in (4,6,8)];x0_=np.median([x.min() for x in row]);x1_=np.median([x.max() for x in row]);x0_=max(x0_,x1_-2*wt_0*C_.get('collar_depth',1.12))   # 땋은 머리·망토가 겹쳐 깃이 뒤로 길게 재지는 것을 막는다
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
    rt,rb,hw_,zb_,zf_=measure_collar();yt=(y1-rt)/SC+YB;yb_=(y1-rb)/SC+YB-C_.get('collar_down',.050);COL_=(yt,yb_,hw_*C_.get('collar_wide',1.07 if RC.get('sex')=='f' else 1.),zb_,zf_)
    NM={}   # 원화에서 깃·안감이 보이는 자리(가슴판 목둘레 안쪽): 천색과 살색이 이어진 덩어리를 위로 채운다
    lab9=cv2.cvtColor(cv2.GaussianBlur(im,(0,0),1.),cv2.COLOR_RGB2LAB).astype(float);ls9=cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float)
    for v9,c9 in (('f',cf),('b',cb)):
        r0=int(rt);r1=int(rt+.13*(y1-y0));W9=int(.20*SC);x0=int(c9-W9);z9=lab9[r0:r1,x0:x0+2*W9];nv=(z9[...,2]<118)&(z9[...,0]<112);sk9=np.hypot(z9[...,1]-ls9[1],z9[...,2]-ls9[2])<16;q9=cv2.morphologyEx((nv|sk9).astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)));n9,l9,s9,_=cv2.connectedComponentsWithStats(q9);hw9=int(COL_[2]*FR*SC*1.1);keep9=[k for k in range(1,n9) if s9[k,4]>40 and (l9[2:int(.045*(y1-y0)),W9-hw9:W9+hw9]==k).sum()>25];m9=np.isin(l9,keep9).astype(np.uint8);m9=cv2.morphologyEx(np.pad(m9,20),cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(19,19)))[20:-20,20:-20]>0
        low=np.where(m9.any(0),m9.shape[0]-1-np.argmax(m9[::-1],axis=0),-1);cc9=slice(W9-int(.05*SC),W9+int(.05*SC));deep9=float((low[cc9]>.80*(r1-r0)).mean())
        if deep9>.30 and C_.get('neck_auto',True):   # 깃 바로 밑부터 같은 색 천(앞자락)이 아래까지 이어진다 → 안감이 아니라 겉옷이다: 목둘레는 깃 아랫단으로 잡는다
            lim9=int(rb-r0+.010*(y1-y0));xw9=np.abs(np.arange(m9.shape[1])-W9);low=np.where(xw9<=COL_[2]*FR*SC*1.04,np.maximum(lim9-(xw9/(COL_[2]*FR*SC))**2*.018*(y1-y0),4).astype(int),-1);print('목둘레 %s: 깃 밑이 겉옷으로 이어짐(%.0f%%) → 깃 아랫단에 맞춤'%(v9,deep9*100))
        full9=np.arange(m9.shape[0])[:,None]<=low[None];M9=np.zeros((H,WW),bool);M9[r0:r1,x0:x0+2*W9]=full9;M9[y0:r0,x0:x0+2*W9]=(low>=0)[None];NM[v9]=M9;xs9=np.where(low>=0)[0];NM[v9+'p']=((xs9+x0-c9)/SC/FR*(1 if v9=='f' else -1),(y1-(low[xs9]+r0))/SC+YB)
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
    fm=M=='face';q_=V[fm];cz_=(zb_+zf_)/2;rho=np.hypot(q_[:,0]/COL_[2],(q_[:,2]-cz_)/((zf_-zb_)/2));FW_=RC.get('sex')=='f';lim=C_.get('neck_fit',.95 if FW_ else .86)-(.25 if FW_ else .22)*np.clip((yt-.02-q_[:,1])/.05,0,1);ef=np.clip((yt+(.010 if FW_ else .030)-q_[:,1])/(.024 if FW_ else .034),0,1);ef=ef*ef*(3-2*ef)*np.clip(1.15-wt(['head'])[fm]*1.3,0,1)*np.clip((zf_+.012-q_[:,2])/.02,0,1);k_=np.where(rho>lim,lim/np.maximum(rho,1e-6),1.);k_=1-(1-k_)*ef;q_=q_.copy();q_[:,0]*=k_;q_[:,2]=cz_+(q_[:,2]-cz_)*k_;
    hx_=J['head'];nb_=np.arange(yt-.005,yt+.060,.005);bk_=(q_[:,2]<hx_[2]+.035);hw6=np.array([np.percentile(np.abs(q_[bk_&(np.abs(q_[:,1]-y_)<.004),0]),97) if (bk_&(np.abs(q_[:,1]-y_)<.004)).sum()>6 else np.nan for y_ in nb_])
    if np.isfinite(hw6).sum()>3: j6=int(np.nanargmin(hw6));cap=hw6[j6]*1.01;lo6=(q_[:,1]<nb_[j6]);x6=np.clip(np.abs(q_[:,0]),0,None);q_[lo6,0]=np.sign(q_[lo6,0])*np.minimum(x6[lo6],cap);print('목 벌어짐 폄: 반폭 %.0fmm'%(cap*1000))
    V[fm]=q_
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
                hw=(r_-l_)/2/SC/FR;yc=(y1-(t9+b9)/2)/SC+YB;hh=(b9-t9)/2/SC;BROW_=((t9+b9)/2,b9-t9);X=PQ[i];c=(X.max(0)+X.min(0))/2;e_=(X.max(0)-X.min(0))/2;tq=np.isin(M,('cuirass','cloth'))&(lab==0)&(np.abs(PQ[:,1]-yc)<.03)&(np.abs(PQ[:,0])<.10);zq=PQ[tq][:,2];zc=(zq.max()+zq.min())/2 if tq.sum()>20 else c[2];zh=np.ptp(zq)/2+.014 if tq.sum()>20 else e_[2];sx=np.clip(hw/e_[0],.7,1.1);sz=np.clip(zh/e_[2],.6,1.1);PQ[al]=np.array([0,yc,zc])+(PQ[al]-[0,c[1],c[2]])*[sx,np.clip(hh/e_[1],.4,1.2),sz];print('허리띠: %d~%d줄 반폭 %.0fmm'%(t9,b9,hw*1000))
    for sd,g in (('l',1),('r',-1)):
        j9=pose(np.repeat(J['upperarm_'+sd][None],n_,0),np.zeros(4))[0];c9=(M=='cloth')&(wa[sd]>.02);d9=PQ[c9]-j9;k9=np.exp(-((d9[:,1]+.075)/.045)**2)*np.exp(-(np.linalg.norm(d9,axis=1)/.15)**4)*np.clip((.03-g*d9[:,0])/.05,0,1);PQ[c9]+=np.stack([-g*C_.get('armpit',.034)*k9,-.012*k9,0*k9],1)
    V=pose(PQ,p,True)
    for sd in 'lr':   # 손목 굵기: 게임에서 손만 키우므로 손목·아래팔 살도 같은 비율로 키워 이어지게 한다
        hx9=np.where((M=='hand')&(np.linalg.norm(V-J['hand_'+sd],axis=1)<.24)&((V[:,0]>0)==(sd=='l')))[0]
        if not len(hx9): continue
        u9=J['hand_'+sd]-J['lowerarm_'+sd];u9/=np.linalg.norm(u9);fw9=sum(np.where(np.char.startswith(B[hx9].astype(str)[:,i],('hand',)) if False else np.array([str(x).split('_')[0] in ('hand','index','middle','ring','pinky','thumb') for x in B[hx9][:,i]]),W[hx9][:,i],0) for i in range(B.shape[1]));d9=V[hx9]-J['hand_'+sd];a9=(d9@u9)[:,None]*u9;nr9=np.abs(d9@u9)<.02;cc9=(d9-a9)[nr9].mean(0) if nr9.any() else 0;V[hx9]=J['hand_'+sd]+a9+cc9+(d9-a9-cc9)*(1+(C_.get('hand_big',1.34)*C_.get('wrist',1.26)-1)*(1-fw9))[:,None]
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
                hr=hd[hn]-(hd[hn]@u1)[:,None]*u1;hc=hr.mean(0);rw=np.percentile(np.linalg.norm(hr-hc,axis=1),95)*1.12;cc=hc+(cc-hc)*.25;r1=np.clip(r1,rw+.012,rw+C_.get('cuff_gap',.020))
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
        b9=(M=='boot')&(wt_[sd]>.3)&(V[:,1]>fj[1]+.012);k9=np.clip((V[b9,1]-fj[1]-.012)/.02,0,1)[:,None];a9=ax(V[b9,1]);V[b9]=a9+(V[b9]-a9)*(1-np.array([.24,0,.24])*k9*(0. if 'boots' in RC['parts'] else 1.))
        c9=(M=='cloth')&(wt_[sd]>.3)&(V[:,1]<kj[1]+.050);k9=np.clip((kj[1]+.050-V[c9,1])/.05,0,1)[:,None];a9=ax(V[c9,1]);V[c9]=a9+(V[c9]-a9)*(1-np.array([.10,0,.10])*k9)-np.array([0,.045,0])*k9
    PP=pose(V,p);D_=np.load(HI,allow_pickle=True);D_={k:D_[k] for k in D_.files};D_['D']=V-VR;np.savez(HI,**D_)
# ── 3. 원화 그림 입히기 ──
UP=2 if not LITE else 1;big=[]
art=im.copy().astype(np.uint8);allm=np.zeros((H,WW),bool)
for q_ in FG: allm|=q_[4]
allm=allm|ARMK
er=cv2.erode(allm.astype(np.uint8),np.ones((3,3)))>0;ii=edt(~er,return_distances=False,return_indices=True);art=art[ii[0],ii[1]]
NP8='sl/taw/%s/neck.npz'%RC['id']
if os.path.exists(NP8) and not C_.get('chest_loft') and any(k_=='collar' for k_,_,_ in GROUP):   # 목둘레에 그려진 금테는 지우고 바로 아래 강철을 이어 그린다(입체 금테와 두 겹으로 보이지 않게)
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
    if C_.get('belt',True) is not False: lt9=cv2.cvtColor(np.uint8([[PAL['leather']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float);ok=np.where(clo9&(lab==0)&(PP[:,1]>J['pelvis'][1]-.05)&(np.hypot(s[:,1]-lt9[1],s[:,2]-lt9[2])<13)&(s[:,2]>131),0,ok)   # 그려진 허리띠는 입체 허리띠가 대신한다
    ok=np.where(COLP,ok*np.clip((np.abs(vn[:,2])-.30)/.25,0,1),ok)   # 깃 옆면은 앞뒤 그림이 어깨 것을 집어 오는 자리라 민천으로
    ok=np.where((M=='cuirass')&(np.abs(PP[:,0])>.115)&(s[:,0]>196),0,ok)
    ok=np.where(np.isin(M,('cloth','blue'))&~COLP&((wa['l']>.3)|(wa['r']>.3))&(gold_|(s[:,2]>121))&(not C_.get('pale_sleeve')),0,ok);ok=ok*np.where(NKR,1.,np.clip((face-C_.get('graze',.22))/.20,0,1));uvw[view]=(q[:,:2]/[WW,H],np.clip(face,0,1)**1.5*vis*ok,np.where(vis&(face>.2),dc,np.nan))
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
if C_.get('skirt_hold',True):   # 치마 윗부분은 골반에 붙고 아랫단으로 갈수록 다리를 따라간다(달릴 때 엉덩이 쪽이 부풀지 않게)
    sk9=np.where(np.isin(M,('tabard','blue','cloth','cuirass'))&~CLEAN&(wa['l']<.05)&(wa['r']<.05)&(V[:,1]>J['pelvis'][1]-.34)&(V[:,1]<J['pelvis'][1]+.14))[0];ys9=V[sk9][:,1];tb_9=np.isin(M[sk9],('tabard','blue'));hm9=float(np.percentile(ys9[tb_9],3)) if tb_9.sum()>20 else None
    if hm9 is not None:
        top9=J['pelvis'][1]+.07;t9=np.clip((top9-ys9)/max(top9-hm9,.05),0,1);f9=np.where(tb_9,.12+.62*t9**1.3,np.clip((top9-ys9)/.14,.25,1.));isT=np.array([[str(x).startswith(('thigh','hip_h')) for x in r_] for r_ in B[sk9]]);w0=W[sk9].copy();lost=(w0*isT).sum(1)*(1-f9);w0=np.where(isT,w0*f9[:,None],w0);isP=B[sk9]=='pelvis'
        for r_ in np.where(lost>1e-4)[0]:
            c_=np.where(isP[r_])[0];c_=c_[0] if len(c_) else int(w0[r_].argmin());
            if not len(np.where(isP[r_])[0]): lost[r_]+=w0[r_,c_];w0[r_,c_]=0;B[sk9[r_],c_]='pelvis'
            w0[r_,c_]+=lost[r_]
        W[sk9]=w0;print('치마 윗부분 골반에 고정: 점',int((lost>1e-4).sum()))
for kind,i,al in GROUP:   # 허리띠: 옷 겉면을 한 바퀴 재서 딱 맞게 두르고, 옷은 그 안으로
    if kind=='belt' and C_.get('belt',True) is False: KILL[al]=True;CORSET=True;continue   # 원화에 그려진 허리띠를 그대로 쓴다
    if kind!='belt' or not C_.get('belt_wrap',True): continue
    if BROW_ and BROW_[1]/SC>C_.get('belt_max',.095): KILL[al]=True;CORSET=True;print('허리 가죽이 넓음(%.0fmm): 허리띠가 아니라 코르셋이므로 원화 그림을 그대로 쓴다'%(BROW_[1]/SC*1000));continue
    y0_,y1_=np.percentile(V[i][:,1],[2,98])
    if 'f' in uvw and C_.get('belt_snap',True) and BROW_:   # 입체 허리띠를 옷에 그려진 허리띠 자리로 옮긴다(두 줄로 보이지 않게)
        uq=uvw['f'][0]*[WW,H];fq_=F[np.isin(M[F[:,0]],('cloth','tabard','cuirass','blue'))&~CLEAN[F[:,0]]];fq_=fq_[(V[fq_][:,:,2].mean(1)>0)&(np.abs(V[fq_][:,:,0]).max(1)<.20)];Ta=uq[fq_];hits=[]
        for dx in np.linspace(-.05,.05,11)*SC:   # 그려진 허리띠 한가운데 줄이 지나는 면을 찾아 그 자리의 높이를 면 안에서 잰다
            pt=np.array([cf+dx,BROW_[0]]);a_,b_,c_=Ta[:,0],Ta[:,1],Ta[:,2];dn=(b_[:,1]-c_[:,1])*(a_[:,0]-c_[:,0])+(c_[:,0]-b_[:,0])*(a_[:,1]-c_[:,1]);dn=np.where(np.abs(dn)<1e-9,1e-9,dn);l1=((b_[:,1]-c_[:,1])*(pt[0]-c_[:,0])+(c_[:,0]-b_[:,0])*(pt[1]-c_[:,1]))/dn;l2=((c_[:,1]-a_[:,1])*(pt[0]-c_[:,0])+(a_[:,0]-c_[:,0])*(pt[1]-c_[:,1]))/dn;l3=1-l1-l2;k_=np.where((l1>-.01)&(l2>-.01)&(l3>-.01))[0]
            if len(k_): P_=V[fq_[k_]];Y_=l1[k_]*P_[:,0,1]+l2[k_]*P_[:,1,1]+l3[k_]*P_[:,2,1];Z_=l1[k_]*P_[:,0,2]+l2[k_]*P_[:,1,2]+l3[k_]*P_[:,2,2];hits.append(Y_[Z_.argmax()])
        if len(hits)>2: dy_=float(np.clip(np.median(hits)-(y0_+y1_)/2+C_.get('belt_up',.009),-.08,.08));V[al,1]+=dy_;y0_+=dy_;y1_+=dy_;print('허리띠 자리 옮김 %+.0fmm (줄 %d)'%(dy_*1000,len(hits)))
    in9=np.where(np.isin(M,('cloth','tabard','cuirass','blue'))&(lab!=1)&(lab!=2)&~CLEAN&(V[:,1]>y0_-.012)&(V[:,1]<y1_+.012))[0]
    if len(in9)<30: continue
    zc=(V[in9][:,2].max()+V[in9][:,2].min())/2;pol=lambda P:(np.arctan2(P[:,0],P[:,2]-zc),np.hypot(P[:,0],P[:,2]-zc));ta,ra=pol(V[in9]);TH7=np.linspace(-np.pi,np.pi,72,endpoint=False);RB=np.array([(lambda w_:np.percentile(ra[w_],70) if w_.sum()>3 else np.nan)(np.abs((ta-t_+np.pi)%(2*np.pi)-np.pi)<.16) for t_ in TH7]);RB=gaussian_filter1d(fillp(RB),3.,mode='wrap')+C_.get('belt_out',.004);RB=(RB+np.roll(RB[::-1],1))/2;ev=lambda a:np.interp(a,np.r_[TH7,np.pi],np.r_[RB,RB[0]])
    tb_,rb_=pol(V[i]);rin=np.array([(lambda w_:np.percentile(rb_[w_],20) if w_.sum()>2 else np.nan)(np.abs((tb_-t_+np.pi)%(2*np.pi)-np.pi)<.2) for t_ in TH7]);rin=gaussian_filter1d(fillp(rin),2.,mode='wrap');rv=lambda a:np.interp(a,np.r_[TH7,np.pi],np.r_[rin,rin[0]])
    ta2,ra2=pol(V[al]);ex2=ra2-rv(ta2);ex2=np.where(np.abs(ta2)<.55,ex2,np.clip(ex2,-.001,C_.get('belt_thick',.012)));rn2=ev(ta2)+ex2;V[al,0]=np.sin(ta2)*rn2;V[al,2]=zc+np.cos(ta2)*rn2
    m_=np.clip(np.minimum((V[in9][:,1]-y0_+.012)/.010,(y1_+.012-V[in9][:,1])/.010),0,1);k_=1-m_*(1-np.minimum(1,(ev(ta)-.004)/np.maximum(ra,1e-4)));V[in9,0]*=k_;V[in9,2]=zc+(V[in9,2]-zc)*k_;
    if C_.get('belt_follow',True):   # 허리띠는 바로 밑 옷과 같은 뼈 무게로 움직인다: 몸을 틀어도 그려진 허리띠와 어긋나지 않는다
        nm7=np.unique(B[in9]);DW7=np.stack([np.where(B[in9]==n__,W[in9],0).sum(1) for n__ in nm7],1);dd7,ii7=cKDTree(V[in9]).query(V[al],k=min(10,len(in9)));w7=1/(dd7+.006)**2;w7/=w7.sum(1)[:,None];RW7=(DW7[ii7]*w7[...,None]).sum(1);t7=np.argsort(-RW7,1)[:,:4];x7=np.take_along_axis(RW7,t7,1);x7/=x7.sum(1)[:,None]+1e-9
        if t7.shape[1]==4: B[al]='pelvis';W[al]=0;B[np.ix_(al,range(4))]=nm7[t7];W[np.ix_(al,range(4))]=x7
    print('허리띠 둘레 반지름 %.0f~%.0fmm'%(RB.min()*1000,RB.max()*1000))
SLV=[];HKILL=np.zeros(n_,bool)
def kab(A,B_):
    a=A.mean(0);b=B_.mean(0);U,_,Vt=np.linalg.svd((A-a).T@(B_-b));D_=np.diag([1,1,np.sign(np.linalg.det(Vt.T@U.T))]);R_=Vt.T@D_@U.T;return R_,b-R_@a
if C_.get('sleeve',True):   # 소매를 매끈한 통으로 새로 만든다: 굵기는 지금 소매에서 재고, 무늬는 앞뒤 원화에서
    for sd,lb in (('l',1),('r',2)):
        sl9=np.isin(M,('cloth','blue'))&(lab==lb)&~CLEAN
        if sl9.sum()<80: continue
        S_9,E_9,H_9=J['upperarm_'+sd],J['lowerarm_'+sd],J['hand_'+sd];nz2=lambda v:v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-9);du=nz2(E_9-S_9);dl_=nz2(H_9-E_9);Lu=np.linalg.norm(E_9-S_9);Ll=np.linalg.norm(H_9-E_9)
        cf_9=[al for kind,i,al in GROUP if kind in('cuff','vambrace') and np.linalg.norm(V[al].mean(0)-(E_9+H_9)/2)<.25];z_9=[((V[al]-E_9)@dl_) for al in cf_9];k9=int(np.argmax([z.max() for z in z_9])) if z_9 else -1;end=(z_9[k9].max()-.008 if k9>=0 else Ll*.95)
        vam=[z for z,al in zip(z_9,cf_9) if np.ptp(z)>.07]
        if vam: end=min(end,vam[0].min()+.045)
        # 길: 어깨 안쪽 → 팔꿈치(둥글게) → 손목
        f9=np.r_[np.linspace(-.045,Lu,200),Lu+np.linspace(.001,end,160)];P9=np.where((f9<=Lu)[:,None],S_9+du*f9[:,None],E_9+dl_*(f9-Lu)[:,None]);P9=gaussian_filter1d(P9,C_.get('elbow_round',3.5),axis=0,mode='nearest');P9[0]=S_9-du*.045;sq9=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P9,axis=0),axis=1))];NR=13 if LITE else 46;NA=10 if LITE else 30
        el9=np.interp(Lu,f9,sq9);g9=np.linspace(0,sq9[-1],400);den=1+1.6*np.exp(-((g9-el9)/.05)**2);cm=np.cumsum(den);sr=np.interp(np.linspace(cm[0],cm[-1],NR),cm,g9);C9=np.stack([np.interp(sr,sq9,P9[:,c_]) for c_ in range(3)],1);T9=nz2(np.gradient(C9,axis=0));ref=nz2(np.cross(du,dl_)) if np.linalg.norm(np.cross(du,dl_))>.1 else np.array([1.,0,0]);X9=nz2(ref-(T9@ref)[:,None]*T9);Y9=np.cross(T9,X9);an9=np.linspace(0,2*np.pi,NA,endpoint=False)
        tP=cKDTree(P9)
        def par(Q):   # 점 → 길 위 자리·방위·거리
            k_=tP.query(Q)[1];s_=sq9[k_];ix=np.array([np.interp(s_,sr,X9[:,c_]) for c_ in range(3)]).T;iy=np.array([np.interp(s_,sr,Y9[:,c_]) for c_ in range(3)]).T;d=Q-P9[k_];return s_,np.arctan2((d*iy).sum(1),(d*ix).sum(1)),np.hypot((d*iy).sum(1),(d*ix).sum(1))
        sv,av,rv=par(V[sl9]);rv=np.minimum(rv,.11);R9=np.zeros((NR,NA))
        for a in range(NR):
            ds=np.exp(-((sv-sr[a])/.016)**2)+1e-4*np.exp(-((sv-sr[a])/.06)**2)
            for b in range(NA): da=(av-an9[b]+np.pi)%(2*np.pi)-np.pi;w_=ds*np.exp(-(da/.38)**2)+1e-12;R9[a,b]=(w_*rv).sum()/w_.sum()
        R9=gaussian_filter1d(gaussian_filter1d(R9,1.0 if LITE else 2.0,axis=0,mode='nearest'),.6 if LITE else 1.6,axis=1,mode='wrap');md=np.median(R9,1)[:,None];R9=np.clip(R9,md*.80,md*1.22);R9=np.clip(R9+C_.get('sleeve_puff',.002),.036,.092)
        hq=np.where((M=='hand')&(np.linalg.norm(V-H_9,axis=1)<.25))[0]
        if len(hq):   # 살이 소매를 뚫지 않게: 마지막 금테보다 위쪽 살은 버린다
            zh=(V[hq]-E_9)@dl_;zc=z_9[k9].max()-.012 if k9>=0 else Ll*.93;HKILL[hq[zh<zc-.022]]=True
        for z,al in zip(z_9,cf_9):   # 금테·팔보호대 안쪽으로
            s2,a2,r2=par(V[al]);lo,hi=s2.min()-.004,s2.max()+.004;ri=np.percentile(r2,2)-.004;m_=np.clip(np.minimum((sr-lo+.012)/.012,(hi+.012-sr)/.012),0,1);R9=np.minimum(R9,(ri*m_+.2*(1-m_))[:,None])
        # 팔꿈치 뼈: 바깥은 튀어나오고 안쪽은 접힌다. 아래팔은 팔꿈치 밑이 도톰하다
        ot=nz2(du-dl_);ke=int(np.argmin(np.abs(sr-el9)));oa=np.arctan2(ot@Y9[ke],ot@X9[ke]);cd=np.cos(an9-oa)[None];eb=C_.get('elbow_bone',1.);R9=R9+0*eb
        # 팔뚝: 팔꿈치 밑에서 가장 도톰하고 손목까지 고르게 가늘어진다(중간이 꺼지거나 손목이 갑자기 가늘지 않게)
        fa9=sr>el9+.02
        if fa9.sum()>2:
            rt9_=float(np.median(R9[np.abs(sr-el9-.055)<.03])) if (np.abs(sr-el9-.055)<.03).any() else float(np.median(R9[fa9][0]));ua7=(sr>el9-.13)&(sr<el9-.06);ru7=float(np.median(R9[ua7])) if ua7.any() else rt9_;rt9_=max(rt9_,ru7*C_.get('forearm_ratio',.94));ue7=np.clip((sr-el9+.09)/.07,0,1)*(sr<=el9+.02);hq7=(M=='hand')&(np.linalg.norm(V-H_9,axis=1)<.12);hd7=V[hq7]-H_9;h7=np.abs(hd7@dl_)<.016;rw7=float(np.percentile(np.linalg.norm(hd7[h7]-(hd7[h7]@dl_)[:,None]*dl_,axis=1),88)) if h7.sum()>8 else .036;rw7=max(rw7*1.06,rt9_*C_.get('wrist_ratio',.80));t7=np.clip((sr-el9-.05)/max(sr[-1]-el9-.05,.01),0,1)[:,None];ta7=rt9_*(1-t7)+rw7*t7;m7=R9.mean(1)[:,None];R9=np.where(fa9[:,None],R9*(ta7/np.maximum(m7,1e-3))**np.clip((sr-el9-.02)/.03,0,1)[:,None],R9);mE=R9.mean(1)[:,None];tE=ru7*(1-ue7)+rt9_*ue7;R9=np.where((ue7>0)[:,None],R9*(tE[:,None]/np.maximum(mE,1e-3))**ue7[:,None],R9);R9=gaussian_filter1d(R9,.6 if LITE else 1.6,axis=0,mode='nearest');mus=C_.get('arm_muscle',1.);R9=R9*(1+mus*(.050*np.exp(-((sr-el9+.115)/.045)**2)-.070*np.exp(-((sr-el9+.022)/.026)**2)+.045*np.exp(-((sr-el9-.060)/.034)**2)))[:,None]+eb*(.0085*np.exp(-((sr-el9-.002)/.017)**2)[:,None]*np.clip(cd,0,1)**3-.009*np.exp(-((sr-el9)/.015)**2)[:,None]*np.clip(-cd,0,1)**1.5+.0035*(np.exp(-((sr-el9+.024)/.010)**2)+np.exp(-((sr-el9-.026)/.010)**2))[:,None]*np.clip(-cd,0,1)**2);print('팔뚝 %.0f → 손목 %.0fmm'%(rt9_*1000,rw7*1000))
            for z,al in zip(z_9,cf_9):   # 금테·팔보호대가 팔보다 가늘면 팔에 맞춰 키운다
                s2,a2,r2=par(V[al]);need=np.interp(s2,sr,R9.mean(1))+.004;ri=np.percentile(r2,4);k7=max(1.,float(np.median(need))/max(ri,1e-3));k7=min(k7,1.35);ix7=tP.query(V[al])[1];V[al]=P9[ix7]+(V[al]-P9[ix7])*k7 if k7>1.001 else V[al]
        R9[0]*=.55
        Q9=C9[:,None]+R9[...,None]*(np.cos(an9)[None,:,None]*X9[:,None]+np.sin(an9)[None,:,None]*Y9[:,None]);ff=[]
        for a in range(NR-1):
            for b in range(NA): p_,q_,r_,s_=a*NA+b,a*NA+(b+1)%NA,(a+1)*NA+b,(a+1)*NA+(b+1)%NA;ff+=[[p_,q_,s_],[p_,s_,r_]]
        ff=np.array(ff);qv=Q9.reshape(-1,3);fn=np.cross(qv[ff[:,1]]-qv[ff[:,0]],qv[ff[:,2]]-qv[ff[:,0]]);qn=np.zeros_like(qv);[np.add.at(qn,ff[:,i],fn) for i in range(3)];qn=nz2(qn);cen=np.repeat(C9,NA,0);sg=np.sign(((qv-cen)*qn).sum());qn=qn*sg
        if sg>0: ff=ff[:,::-1]   # 고도: 시계 방향이 앞면
        # 뼈 무게: 지금 소매의 무게를 길을 따라 고르게
        nm9=np.unique(B[sl9]);ix9=np.where(sl9)[0];DW=np.stack([np.where(B[ix9]==n__,W[ix9],0).sum(1) for n__ in nm9],1);RW=np.stack([(lambda w_:(w_[:,None]*DW).sum(0)/w_.sum())(np.exp(-((sv-x)/.012)**2)+1e-6*np.exp(-((sv-x)/.08)**2)+1e-12) for x in sr]);RW=gaussian_filter1d(RW,.5 if LITE else 1.2,axis=0,mode='nearest');
        fam=np.array([2 if str(x).startswith(('lowerarm','forearm','wrist','hand')) else (1 if str(x).startswith('elbow') else 0) for x in nm9])   # 팔꿈치 한 점에서 꺾이게: 윗팔·아래팔 뼈를 좁은 폭에서 갈라 쓰고, 꺾이는 자리만 팔꿈치 도우미 뼈
        kk=np.clip((sr-el9)/C_.get('elbow_width',.040)+.5,0,1);kk=kk*kk*(3-2*kk);ge=np.exp(-((sr-el9)/C_.get('elbow_mid',.019))**2)*(.92 if (fam==1).any() else 0);nr_=lambda X_:X_/np.maximum(X_.sum(1),1e-9)[:,None];U_=RW*(fam==0);L_9=RW*(fam==2);U_[U_.sum(1)<1e-6]=(nm9=='upperarm_'+sd)*1.;L_9[L_9.sum(1)<1e-6]=(nm9=='lowerarm_'+sd)*1.;RW=(nr_(U_)*(1-kk)[:,None]+nr_(L_9)*kk[:,None])*(1-ge)[:,None]+(fam==1)[None]*ge[:,None]
        t4=np.argsort(-RW,1)[:,:4];w4=np.take_along_axis(RW,t4,1);w4/=w4.sum(1)[:,None];nb9=W.shape[1];bq=np.full((NR,nb9),'pelvis',dtype=object);wq_=np.zeros((NR,nb9));bq[:,:4]=nm9[t4];wq_[:,:4]=w4
        # 원화 자리: 윗팔·아래팔을 각각 통째로 원화 자세로 옮긴다
        shd={};pz=[par(V[al])[0] for kind,i,al in GROUP if kind=='pauldron' and np.linalg.norm(V[al].mean(0)-S_9)<.16]
        if pz: pb=float(np.percentile(np.concatenate(pz),88));ss=np.repeat(sr,NA);shd=dict(fade=np.clip((ss-pb-.012)/.030,0,1),ao=.62+.38*np.clip((ss-pb+.015)/.055,0,1))
        up=sl9&(wl[sd]<.05);lo_=sl9&(wl[sd]>.95)
        if up.sum()<12 or lo_.sum()<12: continue
        R1,t1=kab(V[up],PP[up]);R2,t2=kab(V[lo_],PP[lo_]);k2=np.clip((np.repeat(sr,NA)-el9+.03)/.06,0,1);k2=(k2*k2*(3-2*k2))[:,None];pv=(qv@R1.T+t1)*(1-k2)+(qv@R2.T+t2)*k2;pn=nz2((qn@R1.T)*(1-k2)+(qn@R2.T)*k2)
        SLV.append(dict(v=qv,n=qn,f=ff,b=np.repeat(bq,NA,0).astype(str),w=np.repeat(wq_,NA,0),pv=pv,pn=pn,pc=(cen@R1.T+t1)*(1-k2)+(cen@R2.T+t2)*k2,**shd));KILL|=sl9
        if k9>=0 and C_.get('cuff_cap',True):   # 손목 구멍 막기: 마지막 금테 안쪽과 손목 살 사이를 그늘진 소매 천으로 잇는다(손을 꺾어도 속이 비어 보이지 않게)
            ac=cf_9[k9];zA=(V[ac]-E_9)@dl_;zt_=zA.max()-.005;rim=zA>zA.max()-.020;cA=V[ac][rim].mean(0);cA=cA+dl_*(zt_-(cA-E_9)@dl_);pA=V[ac][rim]-cA;pA=pA-(pA@dl_)[:,None]*dl_;rA=np.linalg.norm(pA,axis=1);aA=np.arctan2(pA@Y9[-1],pA@X9[-1]);NC_=16 if LITE else 40;tC=np.linspace(0,2*np.pi,NC_,endpoint=False);ri_=np.array([np.percentile(rA[np.abs((aA-t_+np.pi)%(2*np.pi)-np.pi)<.45],6) if (np.abs((aA-t_+np.pi)%(2*np.pi)-np.pi)<.45).any() else np.percentile(rA,6) for t_ in tC]);ri_=gaussian_filter1d(ri_,NC_/20,mode='wrap')+.0015
            hh=(M=='hand')&(np.linalg.norm(V-H_9,axis=1)<.12);dh=V[hh]-cA;nh=np.abs(dh@dl_)<.012;oh=dh[nh]-(dh[nh]@dl_)[:,None]*dl_ if nh.sum()>6 else np.zeros((1,3));cH=oh.mean(0);rw=float(np.percentile(np.linalg.norm(oh-cH,axis=1),40))*.90 if nh.sum()>6 else float(ri_.mean()*.6);dr=np.cos(tC)[:,None]*X9[-1]+np.sin(tC)[:,None]*Y9[-1]
            rg=[cA-dl_*.016+dr*ri_[:,None],cA-dl_*.002+dr*ri_[:,None]*.995,cA+dl_*.0015+(dr*ri_[:,None]*.90+cH*.2),cA-dl_*.003+cH*.8+dr*(rw*.6+ri_.mean()*.4),cA-dl_*.012+cH+dr*rw];cv_=np.concatenate(rg);cf_=[]
            for a in range(len(rg)-1):
                for b in range(NC_): p_,q_,r_,s_=a*NC_+b,a*NC_+(b+1)%NC_,(a+1)*NC_+b,(a+1)*NC_+(b+1)%NC_;cf_+=[[p_,q_,s_],[p_,s_,r_]]
            cf_=np.array(cf_);fn=np.cross(cv_[cf_[:,1]]-cv_[cf_[:,0]],cv_[cf_[:,2]]-cv_[cf_[:,0]]);cn=np.zeros_like(cv_);[np.add.at(cn,cf_[:,i_],fn) for i_ in range(3)];cn=nz2(cn)
            if (cn[2*NC_:3*NC_]@dl_).mean()<0: cn=-cn
            else: cf_=cf_[:,::-1]
            w0=np.arange(n_)[ac] if isinstance(ac,slice) else np.asarray(ac);w0=w0 if w0.dtype!=bool else np.where(w0)[0];SLV.append(dict(v=cv_,n=cn,f=cf_,b=np.tile(B[w0[0]].astype(str),(len(cv_),1)),w=np.tile(W[w0[0]],(len(cv_),1)),pv=cv_,pn=cn,pc=cv_,ao=np.repeat([.8,.85,.72,.50,.34],NC_)))
        print('소매 %s: 굵기 %.0f~%.0fmm, 길이 %.0fmm'%(sd,R9[2:].min()*1000,R9.max()*1000,sq9[-1]*1000))
def okj(x):   # NaN 이 든 설정은 게임 엔진이 못 읽는다 → 빈 값으로
    return {k:okj(v) for k,v in x.items()} if isinstance(x,dict) else [okj(v) for v in x] if isinstance(x,(list,tuple)) else (None if isinstance(x,float) and not np.isfinite(x) else x)
def clean_(o):   # 숫자가 아닌 값(NaN)이 섞인 점은 그 면만 버린다: 하나 때문에 통째로 멈추지 않게
    for m_ in o:
        q=o[m_]
        for k_,w_ in (('n',3),('u',2),('u2',2),('c',3),('w',0)):
            x=np.array(q[k_],float);b_=~np.isfinite(x)
            if b_.any(): x[b_]=0 if k_!='n' else .577;q[k_]=x.tolist();print('이상한 값 고침',m_,k_,int(b_.sum()))
        v=np.array(q['v'],float).reshape(-1,3);b_=~np.isfinite(v).all(1)
        if b_.any(): f=np.array(q['i'],int).reshape(-1,3);f=f[~b_[f].any(1)];v[b_]=0;q['v']=v.ravel().tolist();q['i']=f.ravel().tolist();print('이상한 점 버림',m_,int(b_.sum()))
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
        f=np.array(q['i'],int).reshape(-1,3);cm=CL_[sl][f[:,0]]&~KILL[sl][f].any(1);f=f[~KILL[sl][f].any(1)|~CL_[sl][f[:,0]]];cm=CL_[sl][f[:,0]];use_=np.unique(f[cm]);mp_=-np.ones(sl.stop-sl.start,int);mp_[use_]=np.arange(len(use_));gk=use_+sl.start;R_=lambda k_,d:np.array(q[k_],float).reshape(-1,d)[use_].round(5).ravel().tolist()
        nn3=N
        o[m]=dict(v=V[gk].round(5).ravel().tolist(),n=nn3[gk].round(4).ravel().tolist(),u=R_('u',2),u2=R_('u2',2),c=R_('c',3),i=mp_[f[cm]].ravel().tolist(),b=B[gk].ravel().tolist(),w=W[gk].round(4).ravel().tolist());q=dict(q);q['i']=f[~cm].ravel().tolist()
        if not (~cm).any(): continue
    if m=='gold' and C_.get('paint_gold',True): continue   # 금테는 원화 그림이 대신한다
    if m=='face':   # 깃 속에 묻히는 목 아래는 살 대신 안감으로
        f=np.array(q['i'],int).reshape(-1,3);yy=V[sl][:,1];fr_=np.clip((V[sl][:,2]-J['neck_01'][2]-.02)/.05,0,1);th_=J['neck_01'][1]+C_.get('neck',-.025 if RC.get('sex')=='f' else .030)-C_.get('neck_front',.030 if RC.get('sex')=='f' else .072)*fr_;cx_=np.clip((C_.get('neck_open',.058)-np.abs(V[sl][:,0]-J['neck_01'][0]))/.012,0,1)*fr_;th_=th_-.020-C_.get('neck_deep',.10)*cx_;V[sl,1]=np.where(np.abs(yy-th_)<.010,th_,yy);yy=V[sl][:,1];up=(yy[f]>=th_[f]-1e-6).all(1);q['i']=f[up].ravel().tolist();vl=V[sl].copy();nk=J['neck_01'];dn=np.clip((nk[1]+.005-vl[:,1])/.03,0,1)[:,None];vl=vl+(np.array([nk[0],0,nk[2]])-vl)*[1,0,1]*.16*dn;o['cloth#']={**q,'v':vl.round(5).ravel().tolist(),'i':f[(~up)&(np.hypot(vl[f][:,:,0]-nk[0],vl[f][:,:,2]-nk[2]).max(1)<C_.get('lining',.078))&(vl[f][:,:,2].min(1)>nk[2]-.01)].ravel().tolist(),'c':[.8]*(3*len(yy))}
    if m=='hand' and HKILL.any(): f=np.array(q['i'],int).reshape(-1,3);q['i']=f[~HKILL[sl][f].all(1)].ravel().tolist()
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
def loops(q):   # 면의 열린 가장자리를 차례대로 이은 고리들
    P0=np.array(q['v'],float).reshape(-1,3);f=np.array(q['i'],int).reshape(-1,3);_,fi,iv=np.unique(P0.round(4),axis=0,return_index=True,return_inverse=True);iv=iv.ravel();g=iv[f];E={}
    for t in g:
        for a,b in((t[0],t[1]),(t[1],t[2]),(t[2],t[0])):
            if a!=b: k=(min(a,b),max(a,b));E[k]=E.get(k,0)+1
    ad={}
    for (a,b),n in E.items():
        if n==1: ad.setdefault(a,[]).append(b);ad.setdefault(b,[]).append(a)
    seen=set();L=[]
    for s0 in sorted(ad):
        if s0 in seen or len(ad[s0])!=2: continue
        p=[s0];seen.add(s0);c=ad[s0][0];ok=True
        while c!=s0:
            if c in seen or len(ad[c])!=2: ok=False;break
            p.append(c);seen.add(c);n=[x for x in ad[c] if x!=p[-2]];c=n[0] if n else s0
        if ok and len(p)>=10: L.append(np.array(p))
    return P0,iv,fi,L
def trim(m,w,h,sm,keep=lambda P:np.ones(len(P),bool)):   # 원화에 금테가 있는 가장자리에 입체 금테를 두른다
    if m not in o: return
    q=o[m];P0,iv,fi,L=loops(q);N0=np.array(q['n'],float).reshape(-1,3);C0=np.array(q['c'],float).reshape(-1,3);U0=np.array(q['u'],float).reshape(-1,2);b0_=np.array(q['b']).reshape(len(P0),-1);w0_=np.array(q['w'],float).reshape(len(P0),-1);cm=np.array([P0[iv==0].mean(0)]) if 0 else None
    if m=='steel@':   # 다리를 도는 판 끝을 원화 금테 자리에 맞춰 줄이거나 늘린다
        la7=cv2.cvtColor(art,cv2.COLOR_RGB2LAB).astype(float);G7=(la7[...,2]>150)&(la7[...,0]>75)
        U29=np.array(q['u2'],float).reshape(-1,2)
        for p in L:
            vi=fi[p];P=P0[vi]
            if np.ptp(P[:,1])>.11: continue
            near=cKDTree(P).query(P0)[0];bd=near<.14;up=1 if np.median(P0[bd][:,1])>np.median(P[:,1]) else -1;dy=[]
            for (ux,uy) in np.where((C0[vi][:,:1]>.5),U0[vi],U29[vi]):
                c7=int(ux*WW);r7=int(uy*H);o7=[t_ for t_ in range(-14,46) if 0<=r7-up*t_<H and 0<=c7<WW and G7[r7-up*t_,c7]]
                if o7:
                    a7=o7[0];b7=a7
                    while b7+1 in o7: b7+=1
                    if 4<=b7-a7<=26: dy.append(a7)
            if len(dy)<len(p)*.25: continue
            d7=float(np.percentile(dy,60))/SC
            if d7<.003: continue
            w7=np.clip(1-near/(d7*2.6+.02),0,1);P0[:,1]+=up*d7*w7;U0[:,1]-=up*d7*w7*SC/H;U29[:,1]-=up*d7*w7*SC/H;q['u2']=U29.round(5).ravel().tolist();q['u']=U0.round(5).ravel().tolist();print('판 끝 맞춤 %+.0fmm'%(up*d7*1000))
    la8=cv2.cvtColor(art,cv2.COLOR_RGB2LAB).astype(float);GM=cv2.dilate(((la8[...,2]>150)&(la8[...,0]>80)).astype(np.uint8),np.ones((13,13)))>0;G9=o.setdefault('gold',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));tree=cKDTree(P0);cnt=0
    for p in L:
        vi=fi[p];P=P0[vi];uv=U0[vi];gd=GM[(uv[:,1]*H).astype(int).clip(0,H-1),(uv[:,0]*WW).astype(int).clip(0,WW-1)].mean();kp=keep(P)
        if gd<C_.get('trim_min',.45) or kp.sum()<6: continue
        if not kp.all():   # 짧게 끊긴 토막은 빼고 긴 줄만
            s0_=int(np.where(~kp)[0][0]);rl=np.roll(np.arange(len(kp)),-s0_);run=[];
            for x in rl:
                if kp[x]: run.append(x)
                else:
                    if run and len(run)<14: kp[run]=False
                    run=[]
            if run and len(run)<14: kp[run]=False
            if kp.sum()<6: continue
        per=np.linalg.norm(np.roll(P,-1,0)-P,axis=1);S=P.copy()
        if m=='steel@' and np.ptp(P[:,1])<.11:   # 다리를 한 바퀴 도는 고리: 잔물결을 없앤다
            FQ=np.fft.fft(P,axis=0);FQ[3:-2]=0;P=np.real(np.fft.ifft(FQ,axis=0));tr8=cKDTree(P0);S=P
        elif sm>0: S=gaussian_filter1d(P,sm,axis=0,mode='wrap')
        Nn=np.stack([N0[iv==x].mean(0) for x in p]);Nn=gaussian_filter1d(Nn,1.5,axis=0,mode='wrap');Nn/=np.linalg.norm(Nn,axis=1)[:,None]+1e-9
        for x,y,z in zip(p,S,kp):
            if z: P0[iv==x]=y
        # 안쪽 방향
        T=np.roll(S,-1,0)-np.roll(S,1,0);T/=np.linalg.norm(T,axis=1)[:,None]+1e-9;I=np.cross(Nn,T);nb=np.stack([P0[tree.query_ball_point(x,max(w*2.5,.03))].mean(0) for x in P])-S;I*=np.sign((I*nb).sum())
        ns=4 if LITE else 8;an=np.linspace(0,2*np.pi,ns,endpoint=False)+(np.pi/4 if LITE else 0);ce=S+I*w*.55+Nn*.0015;cx=np.cos(an)[None,:,None];sx=np.sin(an)[None,:,None];k8=1.25 if LITE else 1.
        vr=ce[:,None]+I[:,None]*cx*w*k8+Nn[:,None]*sx*h*k8;nr=I[:,None]*cx/w+Nn[:,None]*sx/h;nr/=np.linalg.norm(nr,axis=2)[...,None];n=len(p);fr=[]
        for a in range(n):
            a2=(a+1)%n
            if not(kp[a] and kp[a2]): continue
            for b in range(ns):
                if LITE and b==2: continue
                p_,q_,r_,s_=a*ns+b,a*ns+(b+1)%ns,a2*ns+b,a2*ns+(b+1)%ns;fr+=[[p_,q_,s_],[p_,s_,r_]]
        fr=np.array(fr);V9=vr.reshape(-1,3);N9=nr.reshape(-1,3);g9=np.cross(V9[fr[:,1]]-V9[fr[:,0]],V9[fr[:,2]]-V9[fr[:,0]]);fr=np.where(((g9*N9[fr].mean(1)).sum(1)>0)[:,None],fr[:,::-1],fr);k0=len(G9['v'])//3;ix=np.repeat(vi,ns);al_=np.r_[0,np.cumsum(per)][:n]
        for k_,x in (('v',V9.round(5)),('n',N9.round(4)),('u',np.stack([np.repeat(al_*8,ns),np.tile(an*.05,n)],1).round(4)),('u2',np.zeros((n*ns,2))),('c',np.full((n*ns,3),.96)),('i',fr+k0),('b',b0_[ix]),('w',w0_[ix])): G9[k_]=list(G9[k_])+x.ravel().tolist()
        d=cKDTree(S[kp]).query(P0)[0];uvg=GM[(U0[:,1]*H).astype(int).clip(0,H-1),(U0[:,0]*WW).astype(int).clip(0,WW-1)];C0[:,2]=np.where((d<(.045 if m=='steel@' and np.ptp(P[:,1])<.11 else w*2.2))&uvg,0,C0[:,2]);cnt+=1
    q['v']=P0.round(5).ravel().tolist();q['c']=C0.round(3).ravel().tolist();print('가장자리 금테',m,cnt,'곳')
if C_.get('trim',False):   # 기본은 끔: 관을 새로 두르는 것보다 원화 금색을 그대로 쓰는 편이 깨끗하다(2027-01-02 비교)
    yt9=J['pelvis'][1]+.06;yb=[V[i][:,1].min() for kind,i,al in GROUP if kind=='belt'];yt9=min(yb)-.012 if yb else yt9
    if CORSET: yt9=J['pelvis'][1]-.10
    kp9=lambda P:(lambda T:(P[:,1]<yt9)&~((P[:,1]>yt9-.07)&(np.abs(T[:,1])<.8*np.linalg.norm(T,axis=1))))(gaussian_filter1d(np.roll(P,-2,0)-np.roll(P,2,0),2,axis=0,mode='wrap'))   # 허리띠에 물린 윗변에는 금테를 두르지 않는다(구불구불한 금줄 방지)
    trim('tabard@',C_.get('trim_cloth',.0105),.0035,.6,kp9);trim('steel@',C_.get('trim_steel',.0085),.0045,.8)
def sub(q,keep):   # 면 골라 내고 안 쓰는 점 정리
    f=np.array(q['i'],int).reshape(-1,3)[keep];us,iv=np.unique(f,return_inverse=True);n0=len(q['v'])//3;q['i']=iv.ravel().tolist()
    for k_ in ("v","n","u","u2","c","b","w"):
        xk=np.array(q[k_],dtype=object if k_=="b" else float).reshape(n0,-1);q[k_]=xk[us].ravel().tolist()
def band(G,c0,ang,rad,y,hh,tt,bn,keep=None):   # 다리를 한 바퀴 도는 매끈한 금테
    ns=4 if LITE else 10;an=np.linspace(0,2*np.pi,ns,endpoint=False)+(np.pi/4 if LITE else 0);d=np.stack([np.sin(ang),0*ang,np.cos(ang)],1);ce=c0+d*rad[:,None];ce[:,1]=y;up=np.array([0,1.,0]);v=ce[:,None]+up*(np.sin(an)[None,:,None]*hh)+d[:,None]*(np.cos(an)[None,:,None]*tt);n_9=up*(np.sin(an)[None,:,None]/hh)+d[:,None]*(np.cos(an)[None,:,None]/tt);n_9/=np.linalg.norm(n_9,axis=2)[...,None];N_=len(ang);f=[]
    for a in range(N_):
        if keep is not None and not (keep[a] and keep[(a+1)%N_]): continue
        for b in range(ns): p_,q_,r_,s_=a*ns+b,a*ns+(b+1)%ns,(a+1)%N_*ns+b,(a+1)%N_*ns+(b+1)%ns;f+=[[p_,q_,s_],[p_,s_,r_]]
    f=np.array(f);v=v.reshape(-1,3);n_9=n_9.reshape(-1,3);g=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    if (g*n_9[f[:,0]]).sum()>0: f=f[:,::-1]
    nb=len(G['w'])//max(len(G['v'])//3,1) if len(G['v']) else 4;k0=len(G['v'])//3;m=len(v)
    for k_,x in (('v',v.round(5)),('n',n_9.round(4)),('u',np.stack([np.repeat(np.arange(N_)*.1,ns),np.tile(an*.05,N_)],1)),('u2',np.zeros((m,2))),('c',np.full((m,3),.96)),('i',f+k0),('w',np.tile([1.]+[0.]*(nb-1),(m,1)))): G[k_]=list(G[k_])+x.ravel().tolist()
    G['b']=list(G['b'])+([bn]+['pelvis']*(nb-1))*m
HEM=None
if C_.get('hem_cut',True) and 'cuirass@' in o:   # 가슴판 아랫단: 앞·뒤에서 잰 높이를 옆으로 이어, 그 밑으로 늘어진 조각은 버린다(옆구리 번짐 방지)
    q=o['cuirass@'];Vc=np.array(q['v'],float).reshape(-1,3);Uc=np.array(q['u'],float).reshape(-1,2);hs_=cv2.cvtColor(art,cv2.COLOR_RGB2HSV).astype(int);px_=hs_[(Uc[:,1]*H).astype(int).clip(0,H-1),(Uc[:,0]*WW).astype(int).clip(0,WW-1)];ok_=(px_[:,1]<58)&(px_[:,2]>80);zc_=(Vc[:,2].max()+Vc[:,2].min())/2;tc_=np.arctan2(Vc[:,0],Vc[:,2]-zc_);tb9=[];hb9=[]
    for t_ in np.radians(np.r_[np.arange(-56,57,8),np.arange(124,181,8),np.arange(-180,-123,8)]):
        w_=(np.abs((tc_-t_+np.pi)%(2*np.pi)-np.pi)<.10)&ok_
        if w_.sum()>4: tb9.append(t_);hb9.append(np.percentile(Vc[w_][:,1],2))
    gp=(px_[:,0]>10)&(px_[:,0]<28)&(px_[:,1]>110)&(px_[:,2]>100)&(np.abs(tc_)>.45)&(np.abs(tc_)<2.7);by_=max([V[i][:,1].max() for kind,i,al in GROUP if kind=='belt'] or [J['pelvis'][1]+.10]);gp&=(Vc[:,1]>by_+.004)&(Vc[:,1]<by_+.16)
    if gp.sum()>5:
        hs=float(np.median(Vc[gp][:,1]));side=np.abs(np.sin(tc_))>.70;low=(Vc[:,1]<hs-.008)&side;f_=np.array(q['i'],int).reshape(-1,3);mv=low[f_].sum(1)>=2;print('가슴판 옆 아랫단 높이 %.3f'%hs)
        if mv.any():   # 가슴판이 아니라 허리 천이다: 천 재질로 옮긴다
            import copy
            tc8=copy.deepcopy(q);sub(tc8,mv);n_t=len(tc8['v'])//3;ct=np.array(tc8['c'],float).reshape(-1,3);ct[:,2]=0;ct[:,1]=np.minimum(ct[:,1],.9);tc8['c']=ct.ravel().tolist();Q=o.setdefault('cloth@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(Q['v'])//3
            for k_ in ('v','n','u','u2','c','b','w'): Q[k_]=list(Q[k_])+list(tc8[k_])
            Q['i']=list(Q['i'])+[x+k0 for x in tc8['i']];sub(q,~mv);print('옆구리 천으로 바꾼 면',int(mv.sum()))
            NT=24 if LITE else 72;th9=np.linspace(-np.pi,np.pi,NT,endpoint=False);rh=np.hypot(Vc[:,0],Vc[:,2]-zc_);nr_=np.abs(Vc[:,1]-hs)<.030;rb=np.array([np.percentile(rh[nr_&(np.abs((tc_-t_+np.pi)%(2*np.pi)-np.pi)<.22)],75) if (nr_&(np.abs((tc_-t_+np.pi)%(2*np.pi)-np.pi)<.22)).sum()>1 else np.nan for t_ in th9]);rb=gaussian_filter1d(fillp(rb),NT/48,mode='wrap');hy9=np.array([np.median(Vc[gp&(np.abs((tc_-t_+np.pi)%(2*np.pi)-np.pi)<.20)][:,1]) if (gp&(np.abs((tc_-t_+np.pi)%(2*np.pi)-np.pi)<.20)).sum()>1 else np.nan for t_ in th9]);hy9=np.clip(gaussian_filter1d(fillp(hy9),NT/36,mode='wrap'),hs-.02,hs+.02);HEM=(np.array([0,hs,zc_]),th9,rb,hy9)
if C_.get('ankle_ring',True) and 'greave' in RC['parts'] and 'steel@' in o:   # 발목 금테: 정강이받이 아랫단을 재서 딱 붙는 고리로 새로 두른다(처지거나 끊긴 것은 걷어 낸다)
    la8=cv2.cvtColor(art,cv2.COLOR_RGB2LAB).astype(float);GM=cv2.dilate(((la8[...,2]>150)&(la8[...,0]>80)).astype(np.uint8),np.ones((9,9)))>0;q=o['steel@'];Vs=np.array(q['v'],float).reshape(-1,3);Cs=np.array(q['c'],float).reshape(-1,3);Us=np.array(q['u'],float).reshape(-1,2);NT=16 if LITE else 48;th9=np.linspace(-np.pi,np.pi,NT,endpoint=False)
    for sd in 'lr':
        ft,cf9=J['foot_'+sd],J['calf_'+sd];ax9=lambda y:ft+(cf9-ft)*np.clip((y-ft[1])/(cf9[1]-ft[1]),0,1)[...,None];me=((Vs[:,0]>0)==(sd=='l'))&(Vs[:,1]>ft[1]-.05)&(Vs[:,1]<ft[1]+(cf9[1]-ft[1])*.45);P=Vs[me]
        if len(P)<20: continue
        d=P-ax9(P[:,1]);a9=np.arctan2(d[:,0],d[:,2]);r9=np.hypot(d[:,0],d[:,2]);yb=np.full(NT,np.nan);rb=yb.copy()
        for i_,t_ in enumerate(th9):
            w_=np.abs((a9-t_+np.pi)%(2*np.pi)-np.pi)<(.34 if LITE else .20)
            if w_.sum()>2: yb[i_]=np.percentile(P[w_,1],4);z_=w_&(P[:,1]<yb[i_]+.030);rb[i_]=np.percentile(r9[z_],70) if z_.sum()>1 else np.nan
        if np.isnan(yb).mean()>.5: continue
        yb,rb=fillp(yb),fillp(rb);yb=np.clip(yb,np.median(yb)-.014,np.median(yb)+.014)
        lowp=lambda x:np.real(np.fft.ifft(np.where(np.r_[0,1,2,np.full(NT-5,9),2,1]<3,np.fft.fft(x),0)));yb,rb=lowp(yb),lowp(rb)
        yr=yb+.006;c0=ax9(yr);cm=c0.mean(0)
        if 'gold' in o:
            G=o['gold'];Vg=np.array(G['v'],float).reshape(-1,3);fg_=np.array(G['i'],int).reshape(-1,3);dg=Vg-ax9(Vg[:,1]);bad=((Vg[:,0]>0)==(sd=='l'))&(Vg[:,1]<yr.max()+.016)&(Vg[:,1]>ft[1]-.10)&(np.hypot(dg[:,0],dg[:,2])<.16)
            if bad.any(): sub(G,~bad[fg_].all(1))
        G=o.setdefault('gold',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));band(G,c0,th9,rb+.0035,yr,.0105,.0062,'calf_'+sd)
        uvg=GM[(Us[:,1]*H).astype(int).clip(0,H-1),(Us[:,0]*WW).astype(int).clip(0,WW-1)];Cs[me&(Vs[:,1]<yr.max()+.030)&uvg,2]=0
        # 고리와 신발 사이를 어두운 가죽으로 막는다
        L9=o.setdefault('leather',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));dv=np.stack([np.sin(th9),0*th9,np.cos(th9)],1);r0=c0+dv*rb[:,None];r0[:,1]=yr-.004;r1=c0+dv*(rb*.55)[:,None];r1[:,1]=yr-.010;v=np.vstack([r0,r1]);f=[];k0=len(L9['v'])//3;nb=W.shape[1]
        for a in range(NT): p_,q_=a,(a+1)%NT;f+=[[p_,q_,NT+q_],[p_,NT+q_,NT+p_]]
        f=np.array(f);g=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])[:,1].mean();f=f[:,::-1] if g<0 else f
        for k_,x in (('v',v.round(5)),('n',np.tile([0,-1.,0],(len(v),1))),('u',np.zeros((len(v),2))),('u2',np.zeros((len(v),2))),('c',np.tile([1,.45,1.],(len(v),1))),('i',f+k0),('w',np.tile([1.]+[0.]*(nb-1),(len(v),1)))): L9[k_]=list(L9[k_])+x.ravel().tolist()
        L9['b']=list(L9['b'])+(['calf_'+sd]+['pelvis']*(nb-1))*len(v);print('발목 금테 %s: 반지름 %.0f~%.0fmm'%(sd,rb.min()*1000,rb.max()*1000))
    q['c']=Cs.round(3).ravel().tolist()
if HEM and not J['pelvis'][1]+.06<HEM[0][1]<J['pelvis'][1]+.30: print('옆구리 금테 뺌: 골반 위 %.0fmm → 가슴판 아랫단이 아니다'%((HEM[0][1]-J['pelvis'][1])*1000));HEM=None
if HEM:   # 옆구리로 이어지는 가슴판 금테
    c0,th9,rb,hs=HEM;band(o.setdefault('gold',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[])),c0,th9,rb+.0015,hs,.0115,.0050,'spine_01' if 'spine_01' in J else 'pelvis',np.abs(np.sin(th9))>.50)
if SLV:
    q=o.setdefault('cloth@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]))
    for z in SLV:
        fb=z['pn'][:,2]>=0;nv=len(z['v']);uv={}
        co={}
        for v_ in 'fb':
            g_=proj(z['pv'],v_);gc=proj(z['pc'],v_);cz=np.clip(np.abs(z['pn'][:,2]),0,1);ph_=np.arccos(cz);wr=C_.get('sleeve_wrap',.86)*(ph_/(np.pi/2))/np.maximum(np.sin(ph_),.05);g_=g_.copy();g_[:,:2]=gc[:,:2]+(g_[:,:2]-gc[:,:2])*np.minimum(wr,1.)[:,None];uv[v_]=g_[:,:2]/[WW,H];x=smp(LA,g_[:,0],g_[:,1]);bg=smp(BGM[...,None].astype(float),g_[:,0],g_[:,1])[:,0];co[v_]=np.clip(((150 if C_.get('pale_sleeve') else 124)-x[:,2])/5,0,1)*(bg<.3)
        f=z['f'];mj=fb[f].sum(1)>=2;idx=np.where(mj[:,None],f,f+nv);us,iv=np.unique(idx,return_inverse=True);fr=us<nv;src=us%nv;k0=len(q['v'])//3;un=np.where(fr[:,None],uv['f'][src],uv['b'][src]);cv=np.where(fr,co['f'][src],co['b'][src])*np.where(fb[src]==fr,1,.1);cv=np.ones(len(cv)) if C_.get('pale_sleeve') else cv
        q['v']=list(q['v'])+z['v'][src].round(5).ravel().tolist();q['n']=list(q['n'])+z['n'][src].round(4).ravel().tolist();q['u']=list(q['u'])+un.round(5).ravel().tolist();q['u2']=list(q['u2'])+un.round(5).ravel().tolist();q['c']=list(q['c'])+np.stack([np.ones(len(us)),z['ao'][src] if 'ao' in z else np.ones(len(us)),(cv*z['fade'][src] if 'fade' in z else np.zeros(len(us)) if 'ao' in z else cv)],1).round(3).ravel().tolist();q['i']=list(q['i'])+(iv.reshape(-1,3)+k0).ravel().tolist();q['b']=list(q['b'])+z['b'][src].ravel().tolist();q['w']=list(q['w'])+z['w'][src].round(4).ravel().tolist()
json.dump(dict(y1=int(y1),sc=float(SC),yb=float(YB),cf=float(cf),cb=float(cb),cs=float(CS),body=RC['art']['body'],pose=[float(x) for x in ph[:4]]),open(OUT+'view.json','w'));clean_(o);json.dump(o,open(OUT+'armor.json','w'));json.dump({k:np.asarray(v).tolist() for k,v in J.items()},open(OUT+'joints.json','w'))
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
LV9=np.ptp(np.load(NPR)['RG'][:,1]) if CUTN and 'RG' in np.load(NPR).files else 1.
if LV9>C_.get('ring_level',.15) and CUTN: print('목둘레 금테 뺌: 높낮이 %.0fmm → 목둘레가 아니라 멜빵·장식 선을 따라갔다'%(LV9*1000))
else:
  if CUTN:
    z9=np.load(NPR);RG,RN=z9['RG'],z9['RN'];st=3 if LITE else 1;RN=gaussian_filter1d(RN,6,axis=0,mode='wrap');RN=RN/np.linalg.norm(RN,axis=1)[:,None];RG,RN=RG[::st],RN[::st];nr=len(RG);T9=np.roll(RG,-1,0)-np.roll(RG,1,0);T9/=np.linalg.norm(T9,axis=1)[:,None];B9=np.cross(T9,RN);ns=5 if LITE else 9;an=np.linspace(0,2*np.pi,ns,endpoint=False);w9,h9=(z9['TW'][::st]*.56)[:,None,None],.0052
    vr=RG[:,None]+B9[:,None]*np.cos(an)[None,:,None]*w9+RN[:,None]*(np.sin(an)*h9)[None,:,None];nr_=B9[:,None]*np.cos(an)[None,:,None]/w9+RN[:,None]*(np.sin(an)/h9)[None,:,None];nr_/=np.linalg.norm(nr_,axis=2)[...,None];fr=[]
    for a_ in range(nr):
        for b_ in range(ns): p_,q_,r_,s_=a_*ns+b_,a_*ns+(b_+1)%ns,((a_+1)%nr)*ns+b_,((a_+1)%nr)*ns+(b_+1)%ns;fr+=[[p_,q_,s_],[p_,s_,r_]]
    fr=np.array(fr);vr=vr.reshape(-1,3);nr_=nr_.reshape(-1,3);g9=np.cross(vr[fr[:,1]]-vr[fr[:,0]],vr[fr[:,2]]-vr[fr[:,0]])
    fr=np.where(((g9*nr_[fr].mean(1)).sum(1)>0)[:,None],fr[:,::-1],fr)
    cu=np.where((M=='cuirass')&(wt(['upperarm_l','upperarm_r','lowerarm_l','lowerarm_r','shoulder_l','shoulder_r'])<.05))[0];ix=cu[cKDTree(V[cu]).query(vr)[1]];G9=o.setdefault('gold',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(G9['v'])//3;G9['v']+=vr.round(5).ravel().tolist();G9['n']+=nr_.round(4).ravel().tolist();G9['u']+=(np.stack([np.repeat(np.arange(nr)*.1,ns),np.tile(an*.05,nr)],1)).round(4).ravel().tolist();G9['u2']+=[0.]*(2*len(vr));G9['c']+=[.96]*(3*len(vr));G9['i']+=(fr+k0).ravel().tolist();G9['b']+=B[ix].ravel().tolist();G9['w']+=W[ix].round(4).ravel().tolist()
def belly():   # 배 채움: 흉갑 아래~치마 속에 몸통을 한 겹 둔다 → 앞이 트인 치마나 들린 흉갑 사이로 속이 비어 보이지 않게
    from scipy.ndimage import maximum_filter1d
    py=float(J['pelvis'][1]);PV=[];PB=[];PW=[];isc=[]
    for m in ('tabard@','cuirass@','leather','leather2','leather@','steel@'):
        if m not in o: continue
        q=o[m];u=np.unique(np.array(q['i'],int));v=np.array(q['v'],float).reshape(-1,3)[u];k=(v[:,1]>py-.10)&(v[:,1]<py+.30)&(np.abs(v[:,0])<.30);PV.append(v[k]);PB.append(np.array(q['b']).reshape(-1,4)[u][k]);PW.append(np.array(q['w'],float).reshape(-1,4)[u][k])
    PV=np.concatenate(PV);PB=np.concatenate(PB);PW=np.concatenate(PW)
    if len(PV)<60: return
    na=24 if LITE else 64;ys=py+np.array([.235,.20,.165,.13,.095,.06,.02,-.02]);ins=np.array([.014,.011,.008,.007,.006,.007,.016,.040]);zq=PV[(np.abs(PV[:,0])<.05)&(np.abs(PV[:,1]-py-.10)<.10),2];zc=(np.percentile(zq,3)+np.percentile(zq,97))/2;th=np.linspace(-np.pi,np.pi,na,endpoint=False);ta=np.arctan2(PV[:,0],PV[:,2]-zc);rh=np.hypot(PV[:,0],PV[:,2]-zc);R=np.full((len(ys),na),np.nan)
    for i,y in enumerate(ys):
        for j,t in enumerate(th):
            k=(np.abs(PV[:,1]-y)<.030)&(np.abs((ta-t+np.pi)%(2*np.pi)-np.pi)<np.pi/na*1.6)&(rh>.07)
            if k.any(): R[i,j]=np.percentile(rh[k],35)
    for i in range(len(ys)):   # 트인 자리는 옆 각도에서 이어 채운다
        g=np.isfinite(R[i])
        if g.sum()>na*.3: R[i]=np.interp(th,th[g],R[i][g],period=2*np.pi)
        else: R[i]=R[i-1] if i else np.nan
    if not np.isfinite(R).all(): return
    R=gaussian_filter1d(gaussian_filter1d(R,na/40,axis=1,mode='wrap'),.8,axis=0,mode='nearest')-ins[:,None];P=np.stack([np.sin(th)[None]*R,np.repeat(ys[:,None],na,1),zc+np.cos(th)[None]*R],-1).reshape(-1,3);nr=len(ys);f=[]
    for i in range(nr-1):
        for j in range(na): a_,b_=i*na+j,i*na+(j+1)%na;f+=[[a_,b_,b_+na],[a_,b_+na,a_+na]]
    f=np.array(f);n=np.stack([np.repeat(np.sin(th)[None],nr,0),np.zeros((nr,na)),np.repeat(np.cos(th)[None],nr,0)],-1).reshape(-1,3);q=o.get('tabard@') or o['cuirass@'];qv=np.array(q['v'],float).reshape(-1,3);qn=np.array(q['n'],float).reshape(-1,3);qf=np.array(q['i'],int).reshape(-1,3);sg=np.sign((np.cross(qv[qf[:,1]]-qv[qf[:,0]],qv[qf[:,2]]-qv[qf[:,0]])*qn[qf].mean(1)).sum());sf=np.sign((np.cross(P[f[:,1]]-P[f[:,0]],P[f[:,2]]-P[f[:,0]])*n[f].mean(1)).sum())
    if sg!=sf: f=f[:,::-1]
    near=cKDTree(PV).query(P)[1];c9=o['tabard@'] if 'tabard@' in o else o['cloth#'];nb=len(c9['v'])//3;cnt=len(P);lo=np.repeat(ys<py+.08,na);B9=PB[near].copy();W9=PW[near].copy();B9[lo]='pelvis';W9[lo]=[1,0,0,0]
    U9=np.zeros((cnt,2));K9=np.zeros(cnt)   # 원화 입히기: 겉옷이 앞·뒤 그림을 쓰는 자리 식을 재서 그대로 쓴다 → 끊긴 허리띠·치마가 이어져 보인다
    if C_.get('belly_art',True):
        for sg7 in (1,-1):
            X7=[];T7=[]
            for m in ('tabard@','cuirass@'):
                if m not in o: continue
                q7=o[m];v7=np.array(q7['v'],float).reshape(-1,3);n7=np.array(q7['n'],float).reshape(-1,3);c7=np.array(q7['c'],float).reshape(-1,3);u7=np.array(q7['u'],float).reshape(-1,2);k7=(c7[:,2]>.9)&(c7[:,0]>.6)&(n7[:,2]*sg7>.3)&(np.abs(v7[:,1]-py-.1)<.25)&(u7.min(1)>=0);X7.append(v7[k7]);T7.append(u7[k7])
            X7=np.concatenate(X7);T7=np.concatenate(T7)
            if len(X7)<40: continue
            fx=np.polyfit(X7[:,0],T7[:,0],1);fy=np.polyfit(X7[:,1],T7[:,1],1);h7=n[:,2]*sg7>.02;U9[h7]=np.stack([np.polyval(fx,P[h7,0]),np.polyval(fy,P[h7,1])],1);K9[h7]=1
        pxl=art[(U9[:,1]*art.shape[0]).astype(int).clip(0,art.shape[0]-1),(U9[:,0]*art.shape[1]).astype(int).clip(0,art.shape[1]-1)].astype(float);K9*=(smp(BGM[...,None].astype(float),U9[:,0]*WW,U9[:,1]*H)[:,0]<.3)
    c9['v']+=P.round(5).ravel().tolist();c9['n']+=n.round(4).ravel().tolist();c9['u']+=U9.round(5).ravel().tolist();c9['u2']+=[0.]*(2*cnt);c9['c']+=np.stack([np.ones(cnt),np.repeat(np.linspace(.70,.86,nr),na),K9],1).round(3).ravel().tolist();c9['i']+=(f+nb).ravel().tolist();c9['b']+=B9.ravel().tolist();c9['w']+=W9.round(4).ravel().tolist();print('배 채움: 반지름 %.0f~%.0fmm'%(R.min()*1000,R.max()*1000))
if 'cloth#' in o and C_.get('belly',True): belly()
def neckfix():   # 매끈한 목: 턱 바로 밑에서 잰 단면을 깃 속까지 이어 내린다(찢긴 끝·벌어진 살·안감이 보이지 않게). 살색은 얼굴 원화의 목에서
    q=o['face'];v=np.array(q['v'],float).reshape(-1,3);f=np.array(q['i'],int).reshape(-1,3);c=np.array(q['c'],float).reshape(-1,3);u=np.array(q['u'],float).reshape(-1,2);u2=np.array(q['u2'],float).reshape(-1,2);nn=np.array(q['n'],float).reshape(-1,3);b=np.array(q['b']).reshape(-1,4);w=np.array(q['w'],float).reshape(-1,4);us=np.zeros(len(v),bool);us[f]=True;ey=np.array(o['eye']['v'],float).reshape(-1,3)[:,1].mean();hx=J['head'];fm=us&(np.abs(v[:,0]-hx[0])<.012)&(v[:,2]>hx[2])
    if C_.get('profile_fit',True) and not LITE and not float((RC['parts'].get('hair') or {}).get('beard',0)):   # 옆선 맞추기: 코·입술·턱이 나온 정도를 원화 옆얼굴 윤곽에 맞춘다(들어간 입술 때문에 주걱턱으로 보이지 않게)
        import sheets as shp;hp=cv2.cvtColor(cv2.imread(RC['art']['face_sheet']),cv2.COLOR_BGR2RGB);Qp,_=shp.split(hp);ep,xlp,xrp,_h=shp.eyes(hp,Qp[0][4]);dp=(xrp-xlp)/2;edp=float(np.abs(np.array(o['eye']['v'],float).reshape(-1,3)[:,0]-hx[0]).mean());side=Qp[1][4];T9=np.arange(-.4,2.95,.05);pa,pm=[],[]
        xa=[np.where(side[int(ep+t_*dp)])[0] for t_ in T9];rt=float(np.mean([q_.max() for q_ in xa]))>float(np.mean([(q_.max()+q_.min())/2 for q_ in xa]));flip=1
        cm=us&(np.abs(v[:,0]-hx[0])<.014)&(v[:,2]>hx[2])
        for t_,q_ in zip(T9,xa): pa.append(q_.max()/dp);k_=cm&(np.abs(v[:,1]-(ey-t_*edp))<.0035);pm.append(v[k_,2].max()/edp if k_.any() else np.nan)
        pa=gaussian_filter1d(np.array(pa,float),.8);pm=fillp(np.array(pm));rf9=(T9>-.2)&(T9<.35);dz9=(pa-np.median(pa[rf9]))-(pm-np.median(pm[rf9]));dz9=gaussian_filter1d(np.clip(dz9,-.20,.20),1.)*edp*C_.get('profile_k',.9)*np.clip((T9-.25)/.25,0,1)*np.clip((2.75-T9)/.30,0,1)
        if np.abs(dz9).max()<.016:
            tv=(ey-v[:,1])/edp;dv=np.interp(tv,T9,dz9,0,0);zp9=np.interp(tv,T9,pm*edp);sgx=np.interp(tv,[.2,1.1,1.45,2.6],[.013,.019,.036,.042]);wx9=np.exp(-((v[:,0]-hx[0])/sgx)**2/2)*np.clip((v[:,2]-zp9+.055)/.030,0,1)*us;mvz=dv*wx9;v[:,2]+=mvz;sd_=us&(np.abs(nn[:,0])>.5)&(u2.min(1)>=0);sl2=np.polyfit(v[sd_,2],u2[sd_,0],1)[0];u2[:,0]+=sl2*mvz;q['v']=v.round(5).ravel().tolist();q['u2']=u2.round(5).ravel().tolist();print('옆선 맞춤: 입술 %+.1fmm, 턱 끝 %+.1fmm, 가장 큰 %.1fmm'%(np.interp(1.65,T9,dz9)*1000,np.interp(2.4,T9,dz9)*1000,np.abs(dz9).max()*1000))
        else: print('옆선 맞춤 건너뜀: 차이가 너무 커서 잘못 잰 것으로 봄 %.1fmm'%(np.abs(dz9).max()*1000))
    if C_.get('cheek_fit',True) and not LITE and not float((RC['parts'].get('hair') or {}).get('beard',0)):   # 볼·턱 폭 맞추기: 원화 정면에서 살이 끊기는 선을 재서 입 높이부터 턱 끝까지 폭을 맞춘다(얼굴이 길고 턱만 나와 보이지 않게)
        import sheets as shc;hc9=cv2.cvtColor(cv2.imread(RC['art']['face_sheet']),cv2.COLOR_BGR2RGB);Qc,_=shc.split(hc9);ec,xlc,xrc,_h=shc.eyes(hc9,Qc[0][4]);dc=(xrc-xlc)/2;cxc=int((xlc+xrc)/2);Lc=cv2.cvtColor(cv2.GaussianBlur(hc9,(0,0),2),cv2.COLOR_RGB2LAB).astype(float)[...,0];edc=float(np.abs(np.array(o['eye']['v'],float).reshape(-1,3)[:,0]-hx[0]).mean());Tc=np.arange(1.3,2.75,.1);ha,hm=[],[]
        for t_ in Tc:
            rw=Lc[int(ec+t_*dc)];g_=[]
            for s_ in (1,-1): x_=np.arange(int(.5*dc),int(2.4*dc));l_=rw[cxc+s_*x_];d_=l_[:-8]-l_[8:];k_=np.where(d_>9)[0];g_+=[x_[k_[0]+4]/dc] if len(k_) else []
            ha.append(np.mean(g_) if g_ else np.nan);zl_=hx[2]-.045+np.clip((t_-2.0)/.4,0,1)*.085;k_=us&(np.abs(v[:,1]-(ey-t_*edc))<.005)&(v[:,2]>zl_)&(np.abs(v[:,0]-hx[0])<1.95*edc);hm.append(np.percentile(np.abs(v[k_,0]-hx[0]),98)/edc if k_.sum()>8 else np.nan)
        ha,hm=np.array(ha),np.array(hm);ok_=np.isfinite(ha)&np.isfinite(hm)
        if ok_.sum()>len(Tc)*.6:
            md_=np.abs(ha-np.interp(Tc,Tc[ok_],np.convolve(np.pad(ha[ok_],2,'edge'),np.ones(5)/5,'valid')));ok_&=md_<.14;sc_=gaussian_filter1d(np.interp(Tc,Tc[ok_],(ha/hm)[ok_]),2.4,mode='nearest');sc_=np.clip(sc_,.90,C_.get('cheek_max',1.16));kq=np.interp(Tc,[1.3,1.9,2.3],[.30,.45,1.])*C_.get('cheek_k',1.) if RC.get('sex')=='f' else np.full(len(Tc),C_.get('cheek_k',.5));sc_=1+(sc_-1)*kq;print('볼·턱 폭: 원화',ha.round(2).tolist(),'모델',hm.round(2).tolist())
            tv=(ey-v[:,1])/edc;f9=np.interp(tv,np.r_[.9,1.25,Tc,3.0],np.r_[1.,1.+(sc_[0]-1)*.6,sc_,1.]);ax_=np.abs(v[:,0]-hx[0])/edc;wa_=np.clip((ax_-.35)/.75,0,1);wa_=wa_*wa_*(3-2*wa_);wz_=np.clip((v[:,2]-(hx[2]-.045))/.045,0,1);ear_=np.clip((1.95-ax_)/.2,0,1);dx9=(v[:,0]-hx[0])*(f9-1)*wa_*wz_*us*np.maximum(ear_,np.clip((tv-1.5)/.2,0,1));v[:,0]+=dx9;sf9=us&(nn[:,2]>.5)&(u.min(1)>=0);sl3=np.polyfit(v[sf9,0]-dx9[sf9],u[sf9,0],1)[0];u[:,0]+=sl3*dx9
            # 볼~턱 곡면 다듬기: 코·입·귀는 두고 옆면만 고르게 편다
            _,ia,ib=np.unique(v.round(4),axis=0,return_index=True,return_inverse=True);ib=ib.ravel();fa=ib[f];Pa=np.zeros((len(ia),3));np.add.at(Pa,ib,v);Pa/=np.bincount(ib,minlength=len(ia))[:,None];Ea=np.unique(np.sort(np.concatenate([fa[:,[0,1]],fa[:,[1,2]],fa[:,[2,0]]]),1),axis=0);Ea=Ea[Ea[:,0]!=Ea[:,1]];da=np.bincount(Ea.ravel(),minlength=len(ia))[:,None].clip(1);ta_=(ey-Pa[:,1])/edc;xa_=np.abs(Pa[:,0]-hx[0])/edc;wa9=np.clip((ta_-1.35)/.3,0,1)*np.clip((2.95-ta_)/.25,0,1)*np.clip((xa_-.75)/.3,0,1)*np.clip((1.80-xa_)/.15,0,1)*np.clip((Pa[:,2]-(hx[2]-.05))/.04,0,1)
            for it in range(int(C_.get('cheek_iron',26 if RC.get('sex')=='f' else 10))):
                for lm in (.55,-.30): Sa=np.zeros_like(Pa);np.add.at(Sa,Ea[:,0],Pa[Ea[:,1]]);np.add.at(Sa,Ea[:,1],Pa[Ea[:,0]]);Pa=Pa+lm*wa9[:,None]*(Sa/da-Pa)
            v=np.where((wa9[ib]>0)[:,None],Pa[ib],v);q['v']=v.round(5).ravel().tolist();q['u']=u.round(5).ravel().tolist()
    ys=np.arange(ey-.085,ey-.22,-.003);zf=np.array([v[fm&(np.abs(v[:,1]-y)<.004),2].max() if (fm&(np.abs(v[:,1]-y)<.004)).any() else np.nan for y in ys]);zc=np.nanmax(zf[:12]);lo=np.where(~(zf>zc-.030))[0];lo=lo[lo>6]
    if not len(lo): print('매끈한 목: 턱을 못 찾아 건너뜀');return
    ya=ys[lo[0]]-C_.get('neck_cut',.010);yb=min(ya-.06,COL_[0]-.135) if COL_ is not None else ya-.12;na=28 if LITE else 72;th=np.linspace(-np.pi,np.pi,na,endpoint=False);zt=float(zf[lo[0]:lo[0]+4][np.isfinite(zf[lo[0]:lo[0]+4])].min()) if np.isfinite(zf[lo[0]:lo[0]+4]).any() else zc-.06
    import sheets as sh9;h9_=cv2.cvtColor(cv2.imread(RC['art']['face_sheet']),cv2.COLOR_BGR2RGB);Q9,_=sh9.split(h9_);e9,xl9,xr9,_h=sh9.eyes(h9_,Q9[0][4]);d9_=(xr9-xl9)/2;ed9=float(np.abs(np.array(o['eye']['v'],float).reshape(-1,3)[:,0]-hx[0]).mean());cx9=int((xl9+xr9)/2)
    def run9(m,y,x):   # 목 한가운데에서 좌우로 이어진 너비(옆으로 늘어진 머리·귀걸이는 뺀다)
        a=b=int(x);r=m[int(y)]
        while a>0 and r[a-1]: a-=1
        while b<len(r)-1 and r[b+1]: b+=1
        return (b-a)/2
    ra=float(np.median([run9(Q9[0][4],e9+q*d9_,cx9) for q in np.linspace(2.5,3.1,7)]))/d9_*ed9;SL9=C_.get('neck_slant',.24);v[:,1]-=SL9*np.clip(zt-v[:,2],0,.16)   # 비스듬한 자름선: 앞은 턱 밑, 뒤는 깨끗한 목덜미 위
    bd9=us&(np.abs(v[:,1]-ya)<.008)&(v[:,2]<zt+.01);zk=float(np.percentile(v[bd9&(np.abs(v[:,0]-hx[0])<.035),2],4));mw=float(np.percentile(np.abs(v[bd9,0]-hx[0]),94));ra=float(np.clip(ra*C_.get('neck_width',1.),mw*.96,mw*1.30));
    # 목 앞뒤 자리: 원화 옆 그림에서 코끝 기준으로 목 앞선과 뒷선을 잰다. 사람 목은 귀 뒤쪽에서 비스듬히 내려온다
    hv9=cv2.cvtColor(h9_,cv2.COLOR_RGB2HSV).astype(int);sd9=Q9[1][4];sk7=(hv9[...,0]<22)&(hv9[...,1]>55)&(h9_.mean(2)>115)&sd9;nsx=max(np.where(sd9[int(e9+q_*d9_)])[0].max() for q_ in (.8,.9,1.,1.1));fa_,ba_=[],[]
    for q_ in np.arange(3.1,3.75,.1):
        xx_=np.where(sk7[int(e9+q_*d9_)])[0]
        if len(xx_)<20: continue
        cc_=max(np.split(xx_,np.where(np.diff(xx_)>6)[0]+1),key=len);fa_.append((nsx-cc_[-1])/d9_);ba_.append((nsx-cc_[0])/d9_)
    zn_=float(v[us][:,2].max());fk_=False
    if len(fa_)>3 and 1.6<np.median(fa_)<3.2 and 4.5<np.median(ba_)<6.3:
        z1_,z2_=zn_-np.median(fa_)*ed9,zn_-(np.median(ba_)-.10)*ed9;print('목 앞뒤 자리: 앞 %+.0fmm, 뒤 %+.0fmm 옮김'%((z1_-zt)*1000,(z2_-zk)*1000));zt9,zk=float(np.clip(z1_,zt-.035,zt+.015)),float(np.clip(z2_,zk-.045,zk+.02));fk_=True
    else: zt9=zt
    rb_=(zt9-zk)/2;cz=(zt9+zk)/2;R=1/np.sqrt((np.sin(th)/ra)**2+(np.cos(th)/rb_)**2)
    nr=6 if LITE else 14;t=np.linspace(0,1,nr);Y=(ya+.016)*(1-t)+yb*t;e=t*t*(3-2*t);RR=np.repeat(R[None],nr,0);RR[0]-=.0012
    if COL_ is not None:
        e=np.clip((ya-Y)/max(ya-COL_[0]-.002,.012),0,1);e=e*e*(3-2*e)
        cl=.88/np.sqrt((np.sin(th)/COL_[2])**2+(np.cos(th)/((COL_[4]-COL_[3])/2))**2);dz=cz-(COL_[4]+COL_[3])/2;RR=RR*(1-e[:,None])+np.minimum(RR,np.maximum(cl,.040)[None])*e[:,None]
    P=np.stack([hx[0]+np.sin(th)[None]*RR,np.repeat(Y[:,None],na,1),cz+np.cos(th)[None]*RR],-1).reshape(-1,3);sh_up=SL9*np.clip(zt-P[:,2],0,.16)*(1-np.repeat(np.clip(t/.55,0,1),na));N9=np.stack([np.repeat(np.sin(th)[None],nr,0),np.zeros((nr,na)),np.repeat(np.cos(th)[None],nr,0)],-1).reshape(-1,3);g=[]
    for i in range(nr-1):
        for j in range(na): a_,b_=i*na+j,i*na+(j+1)%na;g+=[[a_,b_,b_+na],[a_,b_+na,a_+na]]
    g=np.array(g);sf=np.sign((np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*nn[f].mean(1)).sum());sg=np.sign((np.cross(P[g[:,1]]-P[g[:,0]],P[g[:,2]]-P[g[:,0]])*N9[g].mean(1)).sum());g=g if sf==sg else g[:,::-1]
    near=us&(v[:,1]>ya+.004)&(v[:,1]<ya+.045)&(v[:,2]<zt+.004);kf=near&(nn[:,2]>.5);ks=near&(nn[:,0]>.5)|near&(nn[:,0]<-.5);im=cv2.imread(OUT+'face.png');hh,ww=im.shape[:2];fx=np.polyfit(v[kf,0],u[kf,0],1);yun=v[:,1]+SL9*np.clip(zt-v[:,2],0,.16);fy=np.polyfit(yun[kf],u[kf,1],1);sx=np.polyfit(v[ks,2],u2[ks,0],1);sy=np.polyfit(yun[ks],u2[ks,1],1);U=np.stack([np.polyval(fx,P[:,0]),np.polyval(fy,P[:,1])],1);U2=np.stack([np.polyval(sx,P[:,2]),np.polyval(sy,P[:,1])],1)
    ref=np.median(np.concatenate([im[(u[kf,1]*hh).astype(int).clip(0,hh-1),(u[kf,0]*ww).astype(int).clip(0,ww-1)]]),0).astype(float)
    vt=np.tile(ya+.010+SL9*np.clip(zt-P[:na,2],0,.16),nr)-.25*(ya-np.repeat(Y,na)).clip(0);U[:,1]=np.polyval(fy,vt);U2[:,1]=np.polyval(sy,vt);vm=lambda z:ya+.010+SL9*np.clip(zt-z,0,.16)   # 목 전체를 이음 자리의 살색으로: 위쪽 살과 색이 끊기지 않고, 아래 옷 그림을 짚지 않는다
    a0_=float(np.median(c[near,1]));wf=1-np.clip((np.abs(N9[:,0])-.55)/.3,0,1);wf=np.where(N9[:,2]<0,0,wf);ao=np.interp(np.repeat(Y,na),[yb,(COL_[0]-.03 if COL_ is not None else yb+.03),ya-.004,ya+.008],[.62,.88,a0_,a0_]);iu=np.where(us)[0];iu=iu[cKDTree(v[us]).query(P)[1]];B9=b[iu].copy();W9=w[iu].copy();
    def nw_(y_):   # 높이에 따라 가슴→목→머리로 고르게: 고개를 돌려도 목이 한 덩어리로 휜다
        h_=np.clip((y_-(ya-.030))/.085,0,1);h_=h_*h_*(3-2*h_);l_=np.clip(((ya-.035)-y_)/.060,0,1)*.55;return np.array([['head','neck_01','spine_03','spine_03']]*len(y_)),np.stack([h_,(1-h_)*(1-l_),(1-h_)*l_,0*h_],1)
    B9,W9=nw_(P[:,1])
    kill=(v[f][:,:,1]<ya).all(1);mv=np.zeros(len(v),bool);mv[f[~kill]]=True;mv&=v[:,1]<ya;tm=np.arctan2(v[mv,0]-hx[0],v[mv,2]-cz);rm=np.interp(tm,np.r_[th-2*np.pi,th,th+2*np.pi],np.tile(R,3));v[mv]=np.stack([hx[0]+np.sin(tm)*rm,np.full(mv.sum(),ya),cz+np.cos(tm)*rm],1)   # 걸친 살의 아래 끝을 이음 단면에 정확히 맞춘다
    bl=us&(v[:,1]<ya+.046)&(v[:,1]>=ya)&~mv;tb9=np.arctan2(v[bl,0]-hx[0],v[bl,2]-cz);rb9=np.interp(tb9,np.r_[th-2*np.pi,th,th+2*np.pi],np.tile(R,3));r0=np.hypot(v[bl,0]-hx[0],v[bl,2]-cz);k9=np.clip((.046-(v[bl,1]-ya))/.030,0,1);k9=k9*k9*(3-2*k9)*np.maximum(np.clip((.050-np.abs(r0-rb9))/.040,0,1),np.clip((cz+rb_*.55-v[bl,2])/.045,0,1));rn=r0+(rb9-r0)*k9;v[bl,0]=hx[0]+np.sin(tb9)*rn;v[bl,2]=cz+np.cos(tb9)*rn;nb_=nn[bl]*(1-k9[:,None])+np.stack([np.sin(tb9),0*tb9,np.cos(tb9)],1)*k9[:,None];nn[bl]=nb_/(np.linalg.norm(nb_,axis=1)[:,None]+1e-9);sb9=np.sin(tb9);c[bl,0]=c[bl,0]*(1-k9)+np.where(np.cos(tb9)<0,0,1-np.clip((np.abs(sb9)-.55)/.3,0,1))*k9;c[bl,1]=c[bl,1]*(1-k9)+a0_*k9;kk=k9[:,None];yb9=np.maximum(v[bl,1],ya+.010)+SL9*np.clip(zt-v[bl,2],0,.16);u[bl]=u[bl]*(1-kk)+np.stack([np.polyval(fx,v[bl,0]),np.polyval(fy,yb9)],1)*kk;u2[bl]=u2[bl]*(1-kk)+np.stack([np.polyval(sx,v[bl,2]),np.polyval(sy,yb9)],1)*kk
    nn[mv]=np.stack([np.sin(tm),0*tm,np.cos(tm)],1);u[mv]=np.stack([np.polyval(fx,v[mv,0]),np.polyval(fy,vm(v[mv,2]))],1);u2[mv]=np.stack([np.polyval(sx,v[mv,2]),np.polyval(sy,vm(v[mv,2]))],1);c[mv,1]=a0_;c[mv,0]=np.where(np.cos(tm)<0,0,1-np.clip((np.abs(np.sin(tm))-.55)/.3,0,1))
    # 다림질: 턱선에서 목으로 넘어가는 면을 이웃 점끼리 여러 번 고르게 편다(접힌 자국·돌기 제거). 열린 가장자리는 목 단면에 붙인다
    _,ix9,iv9=np.unique(v.round(4),axis=0,return_index=True,return_inverse=True);iv9=iv9.ravel();fk=iv9[f[~kill]];nw9=len(ix9);Pw=np.zeros((nw9,3));ct=np.bincount(iv9,minlength=nw9)[:,None];np.add.at(Pw,iv9,v);Pw/=ct;E9=np.sort(np.concatenate([fk[:,[0,1]],fk[:,[1,2]],fk[:,[2,0]]]),1);E9=E9[E9[:,0]!=E9[:,1]];E9,ec=np.unique(E9,axis=0,return_counts=True);us9=np.zeros(nw9,bool);us9[fk]=True
    zw=np.clip((ya+C_.get('iron_high',.046)-Pw[:,1])/.026,0,1)*(1-np.clip((Pw[:,2]-(zt+.004))/.022,0,1))*us9;bd=np.zeros(nw9,bool);bd[np.unique(E9[ec==1])]=True;bd&=(Pw[:,1]<ya+.050)&(Pw[:,2]<zt+.004)&(np.hypot(Pw[:,0]-hx[0],Pw[:,2]-cz)>ra*.6)
    tq=np.arctan2(Pw[bd,0]-hx[0],Pw[bd,2]-cz);rq=np.interp(tq,np.r_[th-2*np.pi,th,th+2*np.pi],np.tile(R,3));yb0=Pw[bd,1].copy();dg=np.bincount(E9.ravel(),minlength=nw9)[:,None].clip(1);P0w=Pw.copy()
    for it in range(int(C_.get('iron',40 if not LITE else 10))): S9w=np.zeros_like(Pw);np.add.at(S9w,E9[:,0],Pw[E9[:,1]]);np.add.at(S9w,E9[:,1],Pw[E9[:,0]]);Pw=Pw+.55*zw[:,None]*(S9w/dg-Pw);Pw[bd,1]=yb0
    rp=np.hypot(Pw[:,0]-hx[0],Pw[:,2]-cz);tp=np.arctan2(Pw[:,0]-hx[0],Pw[:,2]-cz);low9=us9&(Pw[:,1]<ya+.050)&(Pw[:,2]<zt+.004)&(rp>ra*.6);rm9=np.array([(lambda k:np.median(rp[k]) if k.any() else np.nan)(low9&(np.abs((tp-x+np.pi)%(2*np.pi)-np.pi)<.16)) for x in th])
    if np.isfinite(rm9).sum()>na*.5: rm9=R.copy() if fk_ else gaussian_filter1d(fillp(rm9),na/30,mode='wrap');g9_=np.interp(tp,np.r_[th-2*np.pi,th,th+2*np.pi],np.tile(rm9,3));kl=low9*np.clip((ya+.056-Pw[:,1])/.030,0,1);kl=kl*kl*(3-2*kl);rn9=rp+(np.clip(rp,g9_*.999,g9_*1.001)-rp)*kl;Pw[:,0]=hx[0]+np.sin(tp)*rn9;Pw[:,2]=cz+np.cos(tp)*rn9
    gn=np.zeros_like(Pw);tn=np.cross(Pw[fk[:,1]]-Pw[fk[:,0]],Pw[fk[:,2]]-Pw[fk[:,0]])*(sf or 1);[np.add.at(gn,fk[:,k_],tn) for k_ in range(3)];gn/=np.linalg.norm(gn,axis=1)[:,None]+1e-12;zz=np.maximum(zw,bd*1.)[iv9][:,None];v=v*(1-zz)+Pw[iv9]*zz if False else np.where((zw+bd)[iv9][:,None]>0,Pw[iv9],v);gb=np.where(bd[:,None],np.stack([np.sin(np.arctan2(Pw[:,0]-hx[0],Pw[:,2]-cz)),0*Pw[:,0],np.cos(np.arctan2(Pw[:,0]-hx[0],Pw[:,2]-cz))],1),gn);nn=nn*(1-zz)+gb[iv9]*zz;nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-9
    rp=np.hypot(Pw[:,0]-hx[0],Pw[:,2]-cz);tp=np.arctan2(Pw[:,0]-hx[0],Pw[:,2]-cz);bq=us9&(np.abs(Pw[:,1]-(ya+.014))<.012)&(rp>ra*.6)&(rp<ra*1.3);mR=np.array([(lambda k:np.percentile(rp[k],30) if k.any() else np.nan)(bq&(np.abs((tp-x+np.pi)%(2*np.pi)-np.pi)<.14)) for x in th])   # 새 목의 윗단을 실제 살 단면에 맞춰 턱이 지지 않게
    if np.isfinite(mR).sum()>na*.5: mR=R.copy() if fk_ else gaussian_filter1d(fillp(mR),na/36,mode='wrap');kt=np.clip(1-np.maximum(t-.03,0)/.30,0,1);kt=(kt*kt*(3-2*kt))[:,None];RN9=np.minimum(RR,(mR-.0003)[None]*(1+.02*np.clip((t-.35)/.65,0,1))[:,None]);P[:,0]=(hx[0]+np.sin(th)[None]*RN9).ravel();P[:,2]=(cz+np.cos(th)[None]*RN9).ravel();bk_=np.clip(-np.repeat(np.cos(th)[None],nr,0).ravel(),0,1)**.8;dn_=np.clip(ya-P[:,1],0,.10);sl_=C_.get('neck_back',.42 if RC.get('sex')=='f' else .25)*dn_*bk_;P[:,2]-=np.minimum(sl_,np.maximum(P[:,2]-((COL_[3]*.86) if COL_ is not None else -.2),0)*bk_)
    print('턱~목 다림질: 최대 %.0fmm'%(np.linalg.norm(Pw-P0w,axis=1).max()*1000))
    zb_w=us&(v[:,1]<ya+.055)&(v[:,2]<zt+.02);b=b.astype(object);b[zb_w],w[zb_w]=nw_(v[zb_w,1]);q['b']=b.ravel().tolist();q['w']=w.round(5).ravel().tolist()
    v[:,1]+=SL9*np.clip(zt-v[:,2],0,.16);P[:,1]+=sh_up
    for ky,x in (('v',v),('n',nn),('u',u),('u2',u2),('c',c)): q[ky]=x.round(5).ravel().tolist()
    q['i']=f[~kill].ravel().tolist();k0=len(v)
    for ky,x in (('v',P),('n',N9),('u',U),('u2',U2),('c',np.stack([wf,ao,np.ones(len(P))],1)),('w',W9)): q[ky]=list(q[ky])+x.round(5).ravel().tolist()
    q['b']=list(q['b'])+B9.ravel().tolist();q['i']+=(g+k0).ravel().tolist()
    if 'cloth#' in o: z=o['cloth#'];zv=np.array(z['v'],float).reshape(-1,3);zf_=np.array(z['i'],int).reshape(-1,3);m=zv[zf_].mean(1);z['i']=zf_[~((m[:,1]>yb-.02)&(np.hypot(m[:,0]-hx[0],m[:,2]-cz)<.12))].ravel().tolist()
    if 'trim' in o: tv=np.array(o['trim']['v'],float).reshape(-1,3);tn=np.array(o['trim']['n'],float).reshape(-1,3);o['trim']['v']=(tv+tn*C_.get('trim_out',.0022)).round(5).ravel().tolist()
    # 목 색 고르기: 이 목이 쓰는 그림 자리만 골라 결·얼룩을 지우고 은은한 명암만 남긴다
    zk_=np.zeros(len(v)+len(P),bool);zk_[k0:]=True;yv=v[:,1]-SL9*np.clip(zt-v[:,2],0,.16);zk_[:len(v)]=us&(yv<ya+.040)&(v[:,2]<zt+.012);Fa=np.array(q['i'],int).reshape(-1,3);Fz=Fa[zk_[Fa].all(1)];img9=im.astype(np.float32);hsv=cv2.cvtColor(im,cv2.COLOR_BGR2HSV);lum9=im.mean(2);skn=((hsv[...,0]<22)&(hsv[...,1]>55)&(lum9>105)).astype(np.float32)
    cq=np.array([[x,ey-.055] for x in (-.046,-.042,-.038,.038,.042,.046)]);cu=(np.stack([np.polyval(fx,cq[:,0]),np.polyval(fy,cq[:,1])],1)*[ww,hh]).astype(int);chk=np.median(np.concatenate([im[max(b_-12,0):b_+12,max(a_-12,0):a_+12].reshape(-1,3) for a_,b_ in cu]),0).astype(np.float32);print('볼 색',chk[::-1].round().tolist())
    for ky in ('u','u2'):
        UV=np.array(q[ky],float).reshape(-1,2);mk=np.zeros((hh,ww),np.uint8);[cv2.fillConvexPoly(mk,np.round(UV[t_]*[ww,hh]).astype(np.int32),255) for t_ in Fz];mk=np.where(skn>0,mk,0).astype(np.uint8);[cv2.fillConvexPoly(mk,np.round(UV[t_]*[ww,hh]).astype(np.int32),255) for t_ in Fz if t_.min()>=k0];mk=cv2.dilate(mk,np.ones((9,9)))
        if ky=='u': mk[:max(0,int(np.polyval(fy,ya+.002)*hh))]=0   # 턱 앞면의 살결은 건드리지 않는다
        ys_,xs_=np.where(mk>0)
        if not len(ys_): continue
        a9,b9_,c9_,d9__=max(ys_.min()-90,0),ys_.max()+90,max(xs_.min()-90,0),xs_.max()+90;sl9_=(slice(a9,b9_),slice(c9_,d9__));m9_=skn[sl9_]*(mk[sl9_]>0);wb9=cv2.GaussianBlur(m9_,(0,0),34)[...,None];avg=cv2.GaussianBlur(img9[sl9_]*m9_[...,None],(0,0),34)/np.maximum(wb9,1e-4);gl=(img9[sl9_]*m9_[...,None]).sum((0,1))/max(m9_.sum(),1);br=avg.mean(2,keepdims=True)/gl.mean();gl=gl*.35+chk*.65*(gl.mean()/chk.mean())*1.0;tgt=gl*np.clip(br,.90,1.08);tgt=np.where(wb9>.004,tgt,gl);kf_=cv2.GaussianBlur((mk[sl9_]>0).astype(np.float32),(0,0),7)[...,None];img9[sl9_]=img9[sl9_]*(1-kf_)+(tgt*.93+img9[sl9_]*skn[sl9_][...,None]*.07+tgt*.07*(1-skn[sl9_][...,None]))*kf_
    # 얼굴 톤 고르기: 볼·입 둘레·턱의 큰 색 차이만 줄인다(입술·수염·그림 선과 살결은 그대로)
    kt9=C_.get('face_tone',.6)
    if kt9:
        x0_,x1_=sorted((np.polyval(fx,[-.075,.075])*ww).astype(int));y0_,y1_=sorted((np.polyval(fy,[ey-.030,ya+.004])*hh).astype(int));x0_,y0_=max(x0_,0),max(y0_,0);sub=img9[y0_:y1_,x0_:x1_];lab9=cv2.cvtColor(sub.clip(0,255).astype(np.uint8),cv2.COLOR_BGR2LAB).astype(np.float32);sk9_=skn[y0_:y1_,x0_:x1_]>0
        if sk9_.mean()>.25:
            ma_,ml_=np.median(lab9[...,1][sk9_]),np.median(lab9[...,0][sk9_]);ok9_=(sk9_&(lab9[...,1]<ma_+9)&(lab9[...,0]>ml_-34)).astype(np.uint8);ok9_=cv2.erode(ok9_,np.ones((5,5))).astype(np.float32);bl_=lambda sg:cv2.GaussianBlur(lab9*ok9_[...,None],(0,0),sg)/np.maximum(cv2.GaussianBlur(ok9_,(0,0),sg)[...,None],1e-3);lo_,hi_=bl_(16*ww/4344*1.6),bl_(110*ww/4344*1.6);dl9=(hi_-lo_)*[.55,1.,1.]*kt9;wy,wx=np.mgrid[0:sub.shape[0],0:sub.shape[1]];ed_=np.clip(np.minimum.reduce([wy/ (sub.shape[0]*.12),wx/(sub.shape[1]*.12),(sub.shape[1]-wx)/(sub.shape[1]*.12)]),0,1);kk_=(cv2.GaussianBlur(ok9_,(0,0),4)*ed_)[...,None];lab9=lab9+dl9*kk_;img9[y0_:y1_,x0_:x1_]=cv2.cvtColor(lab9.clip(0,255).astype(np.uint8),cv2.COLOR_LAB2BGR);print('얼굴 톤 고름: 최대 색 차이 %.0f → %.0f'%(np.abs(hi_-lo_)[ok9_>0].max(),np.abs(hi_-lo_-dl9)[ok9_>0].max()))
    cv2.imwrite(OUT+'face.png',img9.clip(0,255).astype(np.uint8))
    # 목덜미 머리: 뒷머리 아래 끝을 목덜미로 뾰족하게 모아 붙인다(머리와 목 사이가 뚫려 보이지 않게)
    if C_.get('nape_hair',RC.get('sex')=='f') and 'hair' in o:
        h9=o['hair'];hv=np.array(h9['v'],float).reshape(-1,3);hf=np.array(h9['i'],int).reshape(-1,3);hu=np.array(h9['u'],float).reshape(-1,2);_,iw=np.unique(hv.round(4),axis=0,return_inverse=True);iw=iw.ravel();gw=iw[hf];eh=np.sort(np.concatenate([gw[:,[0,1]],gw[:,[1,2]],gw[:,[2,0]]]),1);uh,chh=np.unique(eh,axis=0,return_counts=True);fi=np.full(iw.max()+1,-1);fi[iw]=np.arange(len(hv));be=fi[np.unique(uh[chh==1])];be=be[(hv[be,2]<hx[2]-.020)&(hv[be,1]<ey-.040)&(np.abs(hv[be,0]-hx[0])<.108)]
        if len(be)>8:
            be=be[np.argsort(hv[be,0])];be=be[np.r_[True,np.diff(hv[be,0])>.002]];nb_=len(be);BP=hv[be];fv=np.array(q['v'],float).reshape(-1,3);fu=np.unique(np.array(q['i'],int));fv=fv[fu];ztop=BP[:,1].min();yend=ey-C_.get('nape_end',2.45)*ed9;rows=[];nrw=4 if LITE else 9;UN=[]
            for k_,t_ in enumerate(np.linspace(0,1,nrw)):
                x_=hx[0]+(BP[:,0]-hx[0])*(1-.58*t_**1.2);y_=BP[:,1]*(1-t_)+(yend+np.abs(x_-hx[0])*.55)*t_;cand=fv[(fv[:,2]<hx[2]+.03)];d_,j_=cKDTree(np.c_[cand[:,0]*1.,cand[:,1]]).query(np.c_[x_,y_],k=6);zn=cand[j_][:,:,2].min(1)-.0035;zn=gaussian_filter1d(zn,1.5,mode='nearest');e_=t_**.75;z_=BP[:,2]*(1-e_)+zn*e_;rows.append(np.stack([x_,y_,z_],1));UN.append(np.stack([hu[be,0],hu[be,1]-.16*t_],1))
            NP=np.concatenate(rows);NU=np.concatenate(UN);nf9=np.array([t for a_ in range(nrw-1) for b_ in range(nb_-1) for t in((a_*nb_+b_,a_*nb_+b_+1,(a_+1)*nb_+b_+1),(a_*nb_+b_,(a_+1)*nb_+b_+1,(a_+1)*nb_+b_))]);NN=np.cross(NP[nf9[:,1]]-NP[nf9[:,0]],NP[nf9[:,2]]-NP[nf9[:,0]]);vn_=np.zeros_like(NP);[np.add.at(vn_,nf9[:,k_],NN) for k_ in range(3)];vn_/=np.linalg.norm(vn_,axis=1)[:,None]+1e-12
            if vn_[:,2].mean()>0: vn_=-vn_
            hn=np.array(h9['n'],float).reshape(-1,3);sh_=np.sign((np.cross(hv[hf[:,1]]-hv[hf[:,0]],hv[hf[:,2]]-hv[hf[:,0]])*hn[hf].mean(1)).sum());sn_=np.sign((np.cross(NP[nf9[:,1]]-NP[nf9[:,0]],NP[nf9[:,2]]-NP[nf9[:,0]])*vn_[nf9].mean(1)).sum());nf9=nf9 if sh_==sn_ else nf9[:,::-1];k1=len(hv);cn=np.ones((len(NP),3));cn[:,1]=np.repeat(np.linspace(.92,.70,nrw),nb_);hh_=np.clip((NP[:,1]-(ya-.010))/.060,0,1)
            for ky,x in (('v',NP),('n',vn_),('u',NU),('u2',NU),('c',cn),('w',np.stack([hh_,1-hh_,0*hh_,0*hh_],1))): h9[ky]=list(h9[ky])+x.round(5).ravel().tolist()
            h9['b']=list(h9['b'])+['head','neck_01','spine_03','spine_03']*len(NP);h9['i']=hf.ravel().tolist()+(nf9+k1).ravel().tolist();print('목덜미 머리 붙임: %d점'%len(NP))
    if 'braid' in o:   # 땋은 머리는 목덜미 쪽으로 당겨 붙인다
        bz=o['braid'];bv=np.array(bz['v'],float).reshape(-1,3);tb_=np.clip((ey-.030-bv[:,1])/.07,0,1);bv[:,2]+=C_.get('braid_in',.030)*tb_*tb_*(3-2*tb_);bz['v']=bv.round(5).ravel().tolist()
    print('매끈한 목: 턱 밑 %.0fmm 부터 %.0fmm 내림, 반폭 %.0fmm'%((ey-ya)*1000,(ya-yb)*1000,R[na//4]*1000))
def legloft():   # 다리 갑옷 새로 세우기: 원화 앞·옆 윤곽을 줄마다 재서 매끈한 통으로 만들고 앞·옆·뒤 원화를 그대로 입힌다(금테도 원화 그림). 찢긴 판·처진 금테·신발 위 너덜거림이 사라진다
    h_=cv2.cvtColor(art,cv2.COLOR_RGB2HSV).astype(float);Hh,Ss,Vv=h_[...,0]*2,h_[...,1]/255,h_[...,2]/255;au=(Hh>28)&(Hh<54)&(Ss>.50)&(Vv>.35);st=(Ss<.24)&(Vv>.25);le=(Hh<32)&(Ss>.28)&(Vv>.10)&(Vv<.56)&~au;HT=y1-y0;l1=float(ph[2]);rowY=lambda r:YB+(y1-r)/SC
    def runs(a): e=np.where(np.diff(np.r_[0,a.astype(int),0]))[0].reshape(-1,2);return [x for x in e if x[1]-x[0]>6]
    def pick(m,r,c0,g):   # 한쪽 다리의 좌우 끝
        q=runs(m[r]);q=[x for x in q if (x[0]+x[1])/2*g>c0*g] or q
        if not q: return None
        a,b=max(q,key=lambda x:x[1]-x[0]);
        if a<c0<b: a,b=(int(c0),b) if g>0 else (a,int(c0))
        return a,b
    mid=int(y0+.845*HT);NB=56;made=0;GL=cv2.GaussianBlur(cv2.morphologyEx(au.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))).astype(np.float32),(0,0),1.2)
    KN={};order=[('l',1),('r',-1)]
    for sd,g in order:
        def scan(d,test,lim):
            n=0
            for r in range(mid,lim,d):
                x=pick(masks['f'],r,cf,g)
                if x is None: return r
                n=n+1 if test(r,slice(*x)) else 0
                if n>=7: return r-6*d
            return None
        bot=scan(1,lambda r,x:le[r,x].mean()>.55,y1);cw=lambda x:slice(int(x.start*.65+x.stop*.35),int(x.start*.35+x.stop*.65));cl=(Hh>200)&(Hh<290)&(Ss>.33)&(Vv<.62);top=scan(-1,lambda r,x:(cl|le)[r,cw(x)].mean()>.55 or (st|au)[r,cw(x)].mean()<.20,int(y0+.55*HT))   # 위쪽은 천이나 가죽끈이 나올 때까지
        if g>0 and top is None and len(order)<3: order.append((sd,g));continue   # 반대쪽 다리를 먼저 재고 온다
        ends_=[bot,top];KN.setdefault('b',[]).append(bot);KN.setdefault('t',[]).append(top)
        if top is None or (len(KN['t'])>1 and KN['t'][0] and abs(top-KN['t'][0])>.03*HT): top=next((t for t in KN['t'] if t),None)   # 한쪽이 앞자락에 가리면 반대쪽 값을 쓴다
        if bot is None or top is None or bot-top<.12*HT: print('다리 갑옷 %s: 위아래 끝을 못 찾아 그대로 둠'%sd,bot,top);continue
        bot=bot+int(C_.get('leg_over',.020)*HT);top=max(top-3,0);R=np.arange(top,bot+1);E=[]   # 신발 목까지 조금 덮어 이음새가 벌어지지 않게
        for r in R:
            a=pick(masks['f'],r,cf,g);q=runs(masks['r'][r]);b=pick(masks['b'],r,cb,-g)
            E.append([*(a or (np.nan,)*2),*((q[0][0],q[-1][1]) if q else (np.nan,)*2),*(b or (np.nan,)*2)])
        E=np.array(E,float);E=np.stack([gaussian_filter1d(np.interp(R,R[~np.isnan(e)],e[~np.isnan(e)]),1.6,mode='nearest') for e in E.T],1)
        rr=np.linspace(0,len(R)-1,max(40,int((bot-top)/2.2)));E=np.stack([np.interp(rr,np.arange(len(R)),e) for e in E.T],1);rw=top+rr;NA=len(rr);Y=rowY(rw)
        xa,xb=(E[:,0]-cf)/FR/SC,(E[:,1]-cf)/FR/SC;za,zb=(E[:,2]-CS)/FR/SC,(E[:,3]-CS)/FR/SC;xc=(xa+xb)/2;zc=gaussian_filter1d(za+(zb-za)*.47,NA/10,mode='nearest')
        th=np.linspace(0,2*np.pi,NB,endpoint=False);ex=2/2.25;sx,cz=np.sin(th),np.cos(th);ux=np.sign(sx)*np.abs(sx)**ex;uz=np.sign(cz)*np.abs(cz)**ex
        X=xc[:,None]+ux[None]*((xb-xa)/2)[:,None];Z=zc[:,None]+np.where(uz[None]>0,uz[None]*(zb-zc)[:,None],uz[None]*(zc-za)[:,None]);P=np.stack([X,np.repeat(Y[:,None],NB,1),Z],-1)
        def nrm(P): a=np.roll(P,-1,1)-np.roll(P,1,1);b=np.gradient(P,axis=0);n=np.cross(a,b);n/=np.linalg.norm(n,axis=2)[...,None]+1e-9;o_=P-np.stack([xc[:,None]+0*X,P[...,1],zc[:,None]+0*X],-1);return n*np.sign((n*o_).sum())
        N_=nrm(P);ins=lambda x,a,b:(a+b)/2+(x-(a+b)/2)*np.maximum(1-5./((b-a)/2),.5)
        ry=np.repeat(rw[:,None],NB,1);uf=ins(cf+X*FR*SC,E[:,[0]],E[:,[1]]);ub=ins(cb-X*FR*SC,E[:,[4]],E[:,[5]]);us_=ins(CS+Z*FR*SC,E[:,[2]],E[:,[3]])
        fr=N_[...,2]>=0;az=np.abs(N_[...,2]);tt=np.clip((az-.50)/.22,0,1);gs=lambda x:smp(GL[...,None],x.ravel(),ry.ravel()).reshape(NA,NB);rel=np.where(fr,gs(uf),gs(ub))*tt+gs(us_)*(1-tt);P=P+N_*(.0040*gaussian_filter1d(rel,.7,axis=1,mode='wrap'))[...,None];N_=nrm(P)
        # 위아래 끝을 안으로 말아 속이 보이지 않게
        cap=lambda k,f_:np.stack([xc[k]+(P[k,:,0]-xc[k])*f_,P[k,:,1],zc[k]+(P[k,:,2]-zc[k])*f_],-1)[None];A_=lambda x:np.concatenate([x[:1],x,x[-1:]]);P=np.concatenate([cap(0,.72),P,cap(-1,.72)]);N_=A_(N_);ry,uf,ub,us_,tt,fr=map(A_,(ry,uf,ub,us_,tt,fr));na=NA+2;ao=np.ones((na,NB));ao[0]=ao[-1]=.45
        v=P.reshape(-1,3);n=N_.reshape(-1,3);f=[]
        for a in range(na-1):
            for b in range(NB): p_,q_,r_,s_=a*NB+b,a*NB+(b+1)%NB,(a+1)*NB+b,(a+1)*NB+(b+1)%NB;f+=[[p_,q_,s_],[p_,s_,r_]]
        f=np.array(f);gg=(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*n[f].mean(1)).sum();f=f[:,::-1] if gg>0 else f   # 게임 기준 겉면 방향
        c=J['thigh_'+sd];an=g*l1;legb=ends(sd,('thigh','calf','knee','ankle','foot','ball'));yT,yB=rowY(top),rowY(bot);kn=rot(J['calf_'+sd][None],c,np.array([an]))[0]
        for m_ in list(o):   # 옛 판·금테·속바지를 걷어 낸다
            if m_.startswith('tabard') or m_ in('face','hair','hand','eye','brow','cape','plume','bow','bow_str','bow_arrow','quiver','arrow','braid') or not len(o[m_]['i']): continue
            q=o[m_];v0=np.array(q['v'],float).reshape(-1,3);b0=np.array(q['b']).reshape(len(v0),-1).astype(str);w0=np.array(q['w'],float).reshape(len(v0),-1);lw=np.clip(np.where(np.isin(b0,legb),w0,0).sum(1),0,1);pv=rot(v0,c,an*lw);f0=np.array(q['i'],int).reshape(-1,3);hard=m_[:5] in('steel','gold','leath');lo_=yB-(.030 if hard else -.004);hi_=yT+(.030 if hard else -.012);inn=(lw>.5)&(pv[:,1]<hi_)&(pv[:,1]>lo_)
            kl=inn[f0].all(1) if not hard else inn[f0].sum(1)>=2
            if m_[:4] in('boot','sole'):   # 신발: 정강이받이 아랫단보다 위는 버리고, 윗둘레는 아랫단 안쪽으로 좁힌다
                kl=inn[f0].any(1)&(pv[f0][:,:,1].min(1)>yB-.002);k=(lw>.5)&(pv[:,1]>yB-.018)
                if k.any():
                    t=np.clip((pv[k,1]-(yB-.018))/.018,0,1);d=pv[k][:,[0,2]]-[xc[-1],zc[-1]];a_=np.arctan2(d[:,0],d[:,1]);rg=np.interp(a_%(2*np.pi),np.r_[th,2*np.pi],np.r_[np.hypot(P[-2,:,0]-xc[-1],P[-2,:,2]-zc[-1]),np.hypot(P[-2,0,0]-xc[-1],P[-2,0,2]-zc[-1])]);r0=np.hypot(*d.T);mx=rg*(.99-.06*t)+(1-t)*.12;s_=np.minimum(1,mx/np.maximum(r0,1e-6));pv[k,0]=xc[-1]+d[:,0]*s_;pv[k,2]=zc[-1]+d[:,1]*s_;q['v']=rot(pv,c,-an*lw).round(5).ravel().tolist()
            if kl.any(): sub(q,~kl)
        near_=np.where((M=='cloth')&(wt_[sd]>.5))[0];nv=len(v);vr=rot(v,c,np.full(nv,-an));ix=near_[cKDTree(V[near_]).query(vr)[1]];bb=B[ix].astype(object).copy();ww=W[ix].copy();lowk=v[:,1]<kn[1]-.06;bb[lowk]='calf_'+sd;ww[lowk]=[1]+[0]*(W.shape[1]-1)
        fb=fr.ravel();mj=fb[f].sum(1)>=2;idx=np.where(mj[:,None],f,f+nv);us9,iv=np.unique(idx,return_inverse=True);F_=us9<nv;src=us9%nv;rn=rot(n,np.zeros(3),np.full(nv,-an));u1=np.where(F_[:,None],np.stack([uf.ravel(),ry.ravel()],1)[src],np.stack([ub.ravel(),ry.ravel()],1)[src])/[WW,H];u2=np.stack([us_.ravel(),ry.ravel()],1)[src]/[WW,H];tc=np.where(fb[src]==F_,tt.ravel()[src],0)
        q=o.setdefault('steel@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(q['v'])//3
        for k_,x in(('v',vr[src].round(5)),('n',rn[src].round(4)),('u',u1.round(5)),('u2',u2.round(5)),('c',np.stack([tc,ao.ravel()[src],np.ones(len(src))],1).round(3)),('i',iv.reshape(-1,3)+k0),('b',bb[src]),('w',ww[src].round(4))): q[k_]=list(q[k_])+np.asarray(x).ravel().tolist()
        made+=1;print('다리 갑옷 %s 새로 세움: 높이 %.0f~%.0fmm, 점 %d'%(sd,yB*1000,yT*1000,nv))
    return made
ARMV=[]   # 새로 세운 팔의 점(가슴 통이 옛 조각을 걷어 낼 때 팔은 건드리지 않는다)
def armloft():   # 팔 새로 세우기: 팔이 몸에서 떨어지는 줄부터 손목까지 원화 앞 윤곽의 너비로 둥근 통을 만들고 앞·뒤 원화를 입힌다(소매 이음선·처진 보호대 금테가 사라진다)
    HT=y1-y0;rowY=lambda r:YB+(y1-r)/SC;h_=cv2.cvtColor(art,cv2.COLOR_RGB2HSV).astype(float);Hh,Ss,Vv=h_[...,0]*2,h_[...,1]/255,h_[...,2]/255;au=(Hh>28)&(Hh<54)&(Ss>.50)&(Vv>.35);ls=cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float);la=cv2.cvtColor(art,cv2.COLOR_RGB2LAB).astype(float);skn=(np.hypot(la[...,1]-ls[1],la[...,2]-ls[2])<17)&(la[...,0]>120)&~au;GL=cv2.GaussianBlur(cv2.morphologyEx(au.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))).astype(np.float32),(0,0),1.2)
    def runs(a): e=np.where(np.diff(np.r_[0,a.astype(int),0]))[0].reshape(-1,2);return [x for x in e if x[1]-x[0]>5]
    PO=pose(V,np.asarray(ph[:4],float));a1,a2,l1,e1=[float(x) for x in ph[:4]];made=0;NB=40
    for sd,g in(('l',1),('r',-1)):
        def arm(m,r,c0,g_): q=[x for x in runs(m[r]) if (x[0]-c0)*(x[1]-c0)>0 and ((x[0]+x[1])/2-c0)*g_>.06*HT];return max(q,key=lambda x:abs((x[0]+x[1])/2-c0)) if q else None
        rows=[];hit=0
        for r in range(int(y0+.22*HT),int(y0+.62*HT)):
            a,b=arm(masks['f'],r,cf,g),arm(masks['b'],r,cb,-g)
            if a is None:
                if len(rows)>30: break
                rows=[];continue
            s_=skn[r,a[0]:a[1]].mean();hit=hit+1 if s_>.55 else 0;rows.append((r,*a,*(b if b is not None else (np.nan,)*2)))
            if hit>=6 and len(rows)>30: rows=rows[:-5];break
        if len(rows)<.07*HT: print('팔 %s: 범위를 못 잡아 그대로 둠'%sd,len(rows));continue
        nS=0
        if C_.get('shoulder_loft',True):   # 어깨까지 이어 올린다: 바깥은 원화 윤곽, 안쪽은 어깨 관절 안에 묻는다
            rows=rows[3:];r0,a0,b0_,c0_,d0_=rows[0];xj=abs(rot(J['upperarm_'+sd][None],J['upperarm_'+sd],np.array([0.]))[0][0])-C_.get('shoulder_in',.075);xj=min(xj,COL_[2]*.92) if COL_ is not None else xj;inn=(a0 if g>0 else b0_)*1.;up=[];lost=0
            for r in range(int(r0)-1,int(y0+.10*HT),-1):
                k=np.clip((r0-r)/(.012*HT),0,1);k=k*k*(3-2*k);xi=inn*(1-k)+(cf+g*xj*FR*SC)*k;q=runs(masks['f'][r]);qb=runs(masks['b'][r])
                if not q or not qb: break
                xo=q[-1][1] if g>0 else q[0][0];xo2=qb[0][0] if g>0 else qb[-1][1]
                if C_.get('shoulder_peak',True) and not (q[-1][0]<=cf<=q[-1][1] or q[0][0]<=cf<=q[0][1]):   # 목과 떨어져 솟은 어깨 깃: 제 안쪽 선을 따라 끝까지 올린다
                    en=q[-1][0] if g>0 else q[0][1]
                    if (en-xi)*g>0: xi=float(en)
                xi2=cb-(xi-cf)
                if (xo-xi)*g<.006*HT: break
                up.append((r,*((xi,xo) if g>0 else (xo,xi)),*((xo2,xi2) if g>0 else (xi2,xo2))))
            nS=len(up);rows=up[::-1]+rows
        E=np.array(rows,float);R=E[:,0];E=E[:,1:]
        if not nS: E=E[3:];R=R[3:]
        E=np.stack([gaussian_filter1d(np.interp(R,R[~np.isnan(e)],e[~np.isnan(e)]),1.8,mode='nearest') if (~np.isnan(e)).sum()>10 else np.full(len(R),np.nan) for e in E.T],1)
        if np.isnan(E).any(): print('팔 %s: 뒤 그림에서 팔을 못 찾아 그대로 둠'%sd);continue
        rr=np.linspace(0,len(R)-1,max(28,int(len(R)/2.4)));E=np.stack([np.interp(rr,np.arange(len(R)),e) for e in E.T],1);rw=R[0]+rr;NA=len(rr);Y=rowY(rw);xa,xb=(E[:,0]-cf)/FR/SC,(E[:,1]-cf)/FR/SC;xc=(xa+xb)/2;sl=np.polyfit(Y,xc,1)[0];half=(xb-xa)/2;dp=half/np.sqrt(1+sl**2)*C_.get('arm_deep',1.04);ks=np.clip((R[0]+nS-rw)/(.030*HT),0,1) if nS else np.zeros(NA);ks=ks*ks*(3-2*ks);sw=np.zeros(NA);sm_=np.zeros(NA)
        for k in range(NA):   # 어깨 깊이: 옆 원화 몸 폭에서
            q=runs(masks['r'][int(rw[k])]);sw[k]=(q[-1][1]-q[0][0])/2/FR/SC if q else np.nan;sm_[k]=((q[-1][1]+q[0][0])/2-CS)/FR/SC if q else np.nan
        sw,sm_=fillp(sw),fillp(sm_);dt=np.interp(rw,[R[0],R[0]+.02*HT,R[0]+.06*HT],[.55,.85,1.]);dS=np.minimum(sw*C_.get('shoulder_deep',.80),.135)*dt;dp=dp*(1-ks)+dS*ks
        am=(wa[sd]>.6)&np.isin(M,('cloth','cuff','leather','steel','hand'));zc=np.array([np.median(PO[am&(np.abs(PO[:,1]-y)<.02)][:,2]) if (am&(np.abs(PO[:,1]-y)<.02)).sum()>6 else np.nan for y in Y])
        if np.isnan(zc).mean()>.6: print('팔 %s: 깊이를 못 잡음'%sd);continue
        zc=gaussian_filter1d(fillp(zc),NA/9,mode='nearest');th=np.linspace(0,2*np.pi,NB,endpoint=False);X=xc[:,None]+np.sin(th)[None]*half[:,None];Z=zc[:,None]+np.cos(th)[None]*dp[:,None];P=np.stack([X,np.repeat(Y[:,None],NB,1),Z],-1)
        def nrm(P): a=np.roll(P,-1,1)-np.roll(P,1,1);b=np.gradient(P,axis=0);n=np.cross(a,b);n/=np.linalg.norm(n,axis=2)[...,None]+1e-9;o_=P-np.stack([xc[:,None]+0*X,P[...,1],zc[:,None]+0*X],-1);return n*np.sign((n*o_).sum())
        N_=nrm(P);ins=lambda x,a,b:(a+b)/2+(x-(a+b)/2)*np.maximum(1-4.5/((b-a)/2),.5);wrap=lambda x,a,b:(a+b)/2+(b-a)/2*np.sin(np.clip(np.arcsin(np.clip((x-(a+b)/2)/((b-a)/2),-1,1))*.86,-1.57,1.57))
        ry=np.repeat(rw[:,None],NB,1);uf=ins(wrap(cf+X*FR*SC,E[:,[0]],E[:,[1]]),E[:,[0]],E[:,[1]]);ub=ins(wrap(cb-X*FR*SC,E[:,[2]],E[:,[3]]),E[:,[2]],E[:,[3]]);fr=np.repeat((np.cos(th)>=-1e-6)[None],NA,0);us_=CS+Z*FR*SC;rs_=ry
        if C_.get('arm_side'):   # 옆 원화는 팔을 똑바로 내린 자세: 벌린 팔의 줄을 팔 길이대로 펴서 그 그림의 줄·가운데로 옮긴다
            gx=np.gradient(gaussian_filter1d(xc*FR*SC,NA/12,mode='nearest'),rw);ln=np.sqrt(1+np.minimum(gx**2,.8))*(1-ks)+ks;rl=rw[0]+np.r_[0,np.cumsum(np.diff(rw)*(ln[1:]+ln[:-1])/2)];rs_=np.repeat(rl[:,None],NB,1);HB_=HAND0.copy();HB_[:int(y0+.42*HT)]=0;n_h,l_h,s_h,c_h=cv2.connectedComponentsWithStats(HB_)
            zw=zc[-1]
            if n_h>1:
                kh=1+int(s_h[1:,4].argmax());yy_h,xx_h=np.where(l_h==kh);t_h=yy_h<yy_h.min()+.35*np.ptp(yy_h);zw=(xx_h[t_h].mean()-CS)/FR/SC;rl2=rl[0]+(rl-rl[0])*np.clip((yy_h.min()+4-rl[0])/max(rl[-1]-rl[0],1),.9,1.12);rs_=np.repeat(np.where(ks>0,rl,rl2+(rl-rl2)*ks)[:,None],NB,1);print('팔 옆 그림 %s: 손목 줄 %.0f→%.0f, 가운데 %+.0fmm'%(sd,rl[-1],rl2[-1],(zw-zc[-1])*1000))
            ta=np.clip((rw-rw[0]-nS)/max(rw[-1]-rw[0]-nS,1),0,1);us_=us_+((zw-zc[-1])*ta*FR*SC)[:,None]
        side=np.clip((np.abs(np.sin(th))[None]*((np.sin(th)*g)>0)[None]-.62)/.16,0,1);TT=1-side*(np.maximum(ks,1.) if C_.get('arm_side') else ks)[:,None]
        if C_.get('arm_side') and HAND.any() | HAND0.any():   # 옆 그림에서 손을 지운 자리에는 옷감이 그려져 있다: 그 줄은 앞 그림을 쓴다
            hz_=cv2.dilate((HAND0>0).astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(49,49)))>0;hz_[:int(y0+.42*HT)]=False;hb_=hz_[rs_.round().astype(int).clip(0,H-1),us_.round().astype(int).clip(0,WW-1)]&(side>0);rb_=gaussian_filter1d(hb_.any(1).astype(float),1.5,mode='nearest')[:,None];TT=np.maximum(TT,np.clip(rb_*1.6,0,1))
        us_=us_+DXA
           # 팔 바깥 옆면은 옆 그림으로(앞 그림이 늘어져 줄무늬가 지지 않게)
        gs=lambda x:smp(GL[...,None],x.ravel(),ry.ravel()).reshape(NA,NB);P=P+N_*(.0030*gaussian_filter1d(np.where(fr,gs(uf),gs(ub)),.8,axis=1,mode='wrap'))[...,None];N_=nrm(P)
        cap=lambda k,f_,d_:np.stack([xc[k]+(P[k,:,0]-xc[k])*f_,P[k,:,1]+d_,zc[k]+(P[k,:,2]-zc[k])*f_],-1)[None];A_=lambda x:np.concatenate([x[:1],x,x[-1:]]);P=np.concatenate([cap(0,.85,.010),P,cap(-1,.72,.006)]);N_=A_(N_);ry,uf,ub,fr,us_,TT,rs_=map(A_,(ry,uf,ub,fr,us_,TT,rs_));na=NA+2;ao=np.ones((na,NB));ao[-1]=.35
        v=P.reshape(-1,3);n=N_.reshape(-1,3);nv=len(v);f=[]
        for a in range(na-1):
            for b in range(NB): p_,q_,r_,s_=a*NB+b,a*NB+(b+1)%NB,(a+1)*NB+b,(a+1)*NB+(b+1)%NB;f+=[[p_,q_,s_],[p_,s_,r_]]
        f=np.array(f);gg=(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*n[f].mean(1)).sum();f=f[:,::-1] if gg>0 else f
        src_=np.where((wa[sd]>.15)&np.isin(M,('cloth','hand')))[0];d_,ix=cKDTree(PO[src_]).query(v,k=8);w9=1/(d_+.006);w9/=w9.sum(1)[:,None];wl_=(wl[sd][src_][ix]*w9).sum(1);wa_=(wa[sd][src_][ix]*w9).sum(1);sm=lambda x:gaussian_filter1d(gaussian_filter1d(x.reshape(na,NB,-1),2.,axis=0,mode='nearest'),3.,axis=1,mode='wrap').reshape(nv,-1);wl_=np.clip(sm(wl_)[:,0],0,1);wa_=np.clip(sm(wa_)[:,0],0,1)
        HB=lambda x:'lowerarm_'+sd if ('hand' in x or 'wrist' in x or any(t in x for t in ('index','middle','ring_','pinky','thumb'))) else x   # 손 뼈 몫은 팔뚝이 맡는다(뼈 없는 점이 생기면 가시처럼 튄다)
        BH=np.array([[HB(x) for x in r_] for r_ in B[src_]],dtype=object);keys=sorted({x for x in BH.ravel() if x}|{'lowerarm_'+sd,'clavicle_'+sd});col={k_:j for j,k_ in enumerate(keys)};WM=np.zeros((nv,len(keys)))
        for t in range(8):
            for c_ in range(B.shape[1]):
                nm=BH[ix[:,t],c_];ok=np.array([x in col for x in nm]);i_=np.where(ok)[0];np.add.at(WM,(i_,[col[x] for x in nm[i_]]),W[src_[ix[i_,t]],c_]*w9[i_,t])
        WM=sm(WM);WM[WM.sum(1)<1e-6,col['lowerarm_'+sd]]=1;WM/=WM.sum(1)[:,None]
        if nS:   # 어깨 안쪽(목 쪽)은 팔이 아니라 빗장뼈를 따라간다: 팔을 들어도 목 옆이 벌어지지 않게
            jx=abs(J['upperarm_'+sd][0]);ti=np.clip((v[:,0]*g-(jx-.075))/.070,0,1);ti=ti*ti*(3-2*ti);ti=np.where(v[:,1]>Y[min(nS,NA-1)]-.01,ti,1.);WM=WM*ti[:,None];WM[:,col['clavicle_'+sd]]+=1-ti;wa_=wa_*ti;wl_=wl_*ti
        k4=np.argsort(-WM,1)[:,:W.shape[1]];ww=np.take_along_axis(WM,k4,1);ww/=ww.sum(1)[:,None]+1e-12;bb=np.array(keys,dtype=object)[k4]
        def back(Q,vec=False):   # 원화 자세 → 기본 자세
            z=np.zeros(3);Q=rot(Q,z if vec else J['upperarm_'+sd],-g*a1*wa_);Q=rot(Q,z if vec else J['lowerarm_'+sd],-g*a2*wl_);c=z if vec else J['lowerarm_'+sd];a=-e1*wl_;y,z_=Q[:,1]-c[1],Q[:,2]-c[2];Q=Q.copy();Q[:,1]=c[1]+y*np.cos(a)-z_*np.sin(a);Q[:,2]=c[2]+y*np.sin(a)+z_*np.cos(a);return Q
        vr,nr=back(v),back(n,True);ARMV.append(vr.round(5));rmap=cKDTree(vr);yT,yB=Y[0],Y[-1]
        for m_ in list(o):
            if m_ in('face','hair','hand','eye','brow','lock','cape','plume','bow','bow_str','bow_arrow','quiver','arrow','braid') or not len(o[m_]['i']): continue
            q=o[m_];v0=np.array(q['v'],float).reshape(-1,3);b0=np.array(q['b']).reshape(len(v0),-1).astype(str);w0=np.array(q['w'],float).reshape(len(v0),-1);aw=np.where(np.isin(b0,ends(sd,ARM)),w0,0).sum(1);f0=np.array(q['i'],int).reshape(-1,3);o9=np.where(wa[sd]>.3)[0]
            lw=np.where(np.isin(b0,ends(sd,LOW)),w0,0).sum(1);Q=v0.copy();c=J['lowerarm_'+sd];a=e1*np.clip(lw,0,1);y,z_=Q[:,1]-c[1],Q[:,2]-c[2];Q[:,1]=c[1]+y*np.cos(a)-z_*np.sin(a);Q[:,2]=c[2]+y*np.sin(a)+z_*np.cos(a);Q=rot(Q,c,g*a2*np.clip(lw,0,1));Q=rot(Q,J['upperarm_'+sd],g*a1*np.clip(aw,0,1))
            ins_=(Q[:,0]*g>np.interp(-Q[:,1],-Y,(xc-g*half)*g)-.004)&(Q[:,1]>Y[min(nS,NA-1)]-.02) if nS else np.zeros(len(Q),bool);inn=((aw>.35)|ins_)&(Q[:,1]<yT+(.03 if nS else -.004))&(Q[:,1]>yB-.030);hard=m_[:4] in('gold','stee','leat');kl=inn[f0].sum(1)>=(1 if hard and m_!='steel' else 2);
            if hard and nS:   # 옛 팔목 보호대·금테는 팔 끝 아래로 삐져나온 것까지 걷는다
                lf_=lw[f0].mean(1)>.45;kl=kl|(lf_&(Q[f0][:,:,1].min(1)<Y[min(nS,NA-1)]))
            if m_=='steel' and not nS: kl=inn[f0].all(1)&(Q[f0][:,:,1].max(1)<yT-.02)   # 어깨판은 남긴다
            if m_.startswith(('cuirass','blue','tabard')): kl=np.zeros(len(f0),bool)
            if COL_ is not None and nS: kl&=~((np.hypot(v0[f0][:,:,0],v0[f0][:,:,2]-(COL_[3]+COL_[4])/2).max(1)<COL_[2]*1.30)&(v0[f0][:,:,1].min(1)>COL_[1]-.01))   # 목깃은 남긴다
            if kl.any(): sub(q,~kl)
        fb=fr.ravel();mj=fb[f].sum(1)>=2;idx=np.where(mj[:,None],f,f+nv);us9,iv=np.unique(idx,return_inverse=True);F_=us9<nv;src=us9%nv;u1=np.where(F_[:,None],np.stack([uf.ravel(),ry.ravel()],1)[src],np.stack([ub.ravel(),ry.ravel()],1)[src])/[WW,H];q=o.setdefault('cloth@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(q['v'])//3
        for k_,x in(('v',vr[src].round(5)),('n',nr[src].round(4)),('u',u1.round(5)),('u2',(np.stack([us_.ravel(),rs_.ravel()],1)[src]/[WW,H]).round(5)),('c',np.stack([np.where(fb[src]==F_,TT.ravel()[src],np.where(TT.ravel()[src]>.9,1,0)),ao.ravel()[src],np.ones(len(src))],1).round(3)),('i',iv.reshape(-1,3)+k0),('b',bb[src]),('w',ww[src].round(4))): q[k_]=list(q[k_])+np.asarray(x).ravel().tolist()
        made+=1;print('팔 %s 새로 세움: 높이 %.0f~%.0fmm, 점 %d'%(sd,yB*1000,yT*1000,nv))
    return made
def hiploft():   # 허리·엉덩이 새로 세우기: 팔이 떨어지는 줄부터 가랑이까지 원화 앞·옆 윤곽으로 한 통을 만들고 원화를 입힌다(허리띠·허벅지 판·앞자락이 찢기지 않게)
    HT=y1-y0;rowY=lambda r:YB+(y1-r)/SC;h_=cv2.cvtColor(art,cv2.COLOR_RGB2HSV).astype(float);au=(h_[...,0]*2>28)&(h_[...,0]*2<54)&(h_[...,1]/255>.50)&(h_[...,2]/255>.35);GL=cv2.GaussianBlur(cv2.morphologyEx(au.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))).astype(np.float32),(0,0),1.2)
    def runs(a): e=np.where(np.diff(np.r_[0,a.astype(int),0]))[0].reshape(-1,2);return [x for x in e if x[1]-x[0]>6]
    def mid(m,r,c0):
        q=runs(m[r]);q=[x for x in q if x[0]<=c0<=x[1]];return q[0] if q else None
    pr=int(y1-(J['pelvis'][1]+.04-YB)*SC);top=None
    for r in range(pr,int(y0+.20*HT),-1):   # 위로 올라가며 팔이 몸에 붙는 줄을 찾는다
        if len(runs(masks['f'][r]))<3 or len(runs(masks['b'][r]))<3: top=r+4;break
    bot=None
    for r in range(pr,int(y0+.72*HT)):
        a=mid(masks['f'],r,cf)
        if a is None: bot=r-3;break
    bot=min(bot or 10**6,int(y1-(J['pelvis'][1]-C_.get('hip_low',.165 if 'tasset' in RC['parts'] else .0)-YB)*SC))
    if 'tasset' not in RC['parts'] and 'hip_low' not in C_:   # 치마가 따로 움직이는 차림: 허리띠 바로 밑에서 끝낸다(뛸 때 층이 지지 않게)
        yb7=[V[i][:,1].min() for kind,i,al in GROUP if kind=='belt'];bot=min(bot,int(y1-((min(yb7)-.022 if yb7 else J['pelvis'][1]+.045)-YB)*SC))
    if top is None or bot-top<.08*HT: print('허리 통: 범위를 못 잡아 그대로 둠',top,bot);return 0
    R=np.arange(top,bot+1);E=[]
    for r in R:
        a,b,q=mid(masks['f'],r,cf),mid(masks['b'],r,cb),runs(masks['r'][r]);E.append([*(a if a is not None else (np.nan,)*2),*((q[0][0],q[-1][1]) if q else (np.nan,)*2),*(b if b is not None else (np.nan,)*2)])
    E=np.array(E,float);wd=E[:,1]-E[:,0];jump=np.r_[False,np.abs(np.diff(wd))>.03*HT]
    E[jump]=np.nan;E=np.stack([gaussian_filter1d(np.interp(R,R[~np.isnan(e)],e[~np.isnan(e)]),1.8,mode='nearest') for e in E.T],1);rr=np.linspace(0,len(R)-1,max(40,int((bot-top)/2.2)));E=np.stack([np.interp(rr,np.arange(len(R)),e) for e in E.T],1);rw=top+rr;NA=len(rr);Y=rowY(rw);NB=120
    xa,xb=(E[:,0]-cf)/FR/SC,(E[:,1]-cf)/FR/SC;za,zb=(E[:,2]-CS)/FR/SC,(E[:,3]-CS)/FR/SC;xc=(xa+xb)/2
    # 옆 그림은 팔·손이 몸 밖으로 나올 수 있다: 지금 모델 몸통 깊이에서 크게 벗어나지 않게
    bodv=V[np.isin(M,('cuirass','cloth','tabard','leather','blue'))&(wa['l']<.1)&(wa['r']<.1)]
    for k in range(NA):
        w_=np.abs(bodv[:,1]-Y[k])<.02
        if w_.sum()>10: z0,z1=np.percentile(bodv[w_][:,2],[1,99]);za[k]=np.clip(za[k],z0-.02,z0+.03);zb[k]=np.clip(zb[k],z1-.03,z1+.02)
    za,zb=gaussian_filter1d(za,2.5,mode='nearest'),gaussian_filter1d(zb,2.5,mode='nearest');zc=gaussian_filter1d((za+zb)/2,NA/10,mode='nearest');th=np.linspace(0,2*np.pi,NB,endpoint=False);ex=2/C_.get('hip_square',2.35);sx,cz=np.sin(th),np.cos(th);ux=np.sign(sx)*np.abs(sx)**ex;uz=np.sign(cz)*np.abs(cz)**ex
    X=xc[:,None]+ux[None]*((xb-xa)/2)[:,None];Z=zc[:,None]+np.where(uz[None]>0,uz[None]*(zb-zc)[:,None],uz[None]*(zc-za)[:,None]);P=np.stack([X,np.repeat(Y[:,None],NB,1),Z],-1)
    def nrm(P): a=np.roll(P,-1,1)-np.roll(P,1,1);b=np.gradient(P,axis=0);n=np.cross(a,b);n/=np.linalg.norm(n,axis=2)[...,None]+1e-9;o_=P-np.stack([xc[:,None]+0*X,P[...,1],zc[:,None]+0*X],-1);return n*np.sign((n*o_).sum())
    N_=nrm(P);ins=lambda x,a,b:(a+b)/2+(x-(a+b)/2)*np.maximum(1-6./((b-a)/2),.5);ry=np.repeat(rw[:,None],NB,1);uf=ins(cf+X*FR*SC,E[:,[0]],E[:,[1]]);ub=ins(cb-X*FR*SC,E[:,[4]],E[:,[5]]);us_=CS+Z*FR*SC
    fr=N_[...,2]>=0;hs_=C_.get('hip_side',.18);tt=np.clip((np.abs(N_[...,2])-np.where(ry<RB9,.18,hs_))/.12,0,1);hr=HAND[ry.astype(int).clip(0,H-1),us_.astype(int).clip(0,WW-1)]>0;high=(ry<RB9);tt=np.where(hr|high,1.,tt);tt=gaussian_filter1d(tt,1.5,axis=0,mode='nearest')
    gs=lambda x:smp(GL[...,None],x.ravel(),ry.ravel()).reshape(NA,NB);P=P+N_*(.0045*gaussian_filter1d(np.where(fr,gs(uf),gs(ub))*tt+gs(us_)*(1-tt),.7,axis=1,mode='wrap'))[...,None];N_=nrm(P)
    cap=lambda k,f_,d_:np.stack([xc[k]+(P[k,:,0]-xc[k])*f_,P[k,:,1]+d_,zc[k]+(P[k,:,2]-zc[k])*f_],-1)[None];A_=lambda x:np.concatenate([x[:1],x,x[-1:]]);P=np.concatenate([cap(0,.90,.012),P,cap(-1,.86,.004)]);N_=A_(N_);ry,uf,ub,us_,tt,fr=map(A_,(ry,uf,ub,us_,tt,fr));na=NA+2;ao=np.ones((na,NB));ao[-1]=.45
    v=P.reshape(-1,3);n=N_.reshape(-1,3);nv=len(v);f=[]
    for a in range(na-1):
        for b in range(NB): p_,q_,r_,s_=a*NB+b,a*NB+(b+1)%NB,(a+1)*NB+b,(a+1)*NB+(b+1)%NB;f+=[[p_,q_,s_],[p_,s_,r_]]
    f=np.array(f);gg=(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*n[f].mean(1)).sum();f=f[:,::-1] if gg>0 else f;yT,yB=rowY(top),rowY(bot);armk=ends('l',ARM)+ends('r',ARM)
    for m_ in list(o):
        if m_ in('face','hair','hand','eye','brow','lock','cape','plume','bow','bow_str','bow_arrow','quiver','arrow','braid') or not len(o[m_]['i']): continue
        q=o[m_];v0=np.array(q['v'],float).reshape(-1,3);b0=np.array(q['b']).reshape(len(v0),-1).astype(str);w0=np.array(q['w'],float).reshape(len(v0),-1);aw=np.where(np.isin(b0,armk),w0,0).sum(1);f0=np.array(q['i'],int).reshape(-1,3);hi_=yT-.006;inn=(aw<.25)&(v0[:,1]<hi_)&(v0[:,1]>yB+.006);cen=v0[f0].mean(1)
        if m_.startswith('tabard'): kl=inn[f0].all(1)
        elif m_ in('leather','gold','steel','leather2') or m_.startswith(('steel','leather')): kl=(inn[f0].sum(1)>=1)|((aw[f0].max(1)<.25)&(cen[:,1]>yB-.03)&(cen[:,1]<hi_))
        else: kl=inn[f0].all(1)
        if kl.any(): sub(q,~kl)
    src_=np.where(np.isin(M,('cloth','tabard','cuirass','blue'))&(wa['l']<.1)&(wa['r']<.1))[0];d_,ix=cKDTree(V[src_]).query(v,k=6);w9=1/(d_+.004);keys=sorted({x for a in ix.ravel() for x in B[src_[a]] if x});col={k_:j for j,k_ in enumerate(keys)};WM=np.zeros((nv,len(keys)))
    for t in range(6):
        sb=src_[ix[:,t]]
        for c_ in range(B.shape[1]): np.add.at(WM,(np.arange(nv),[col.get(x,0) for x in B[sb,c_]]),W[sb,c_]*w9[:,t]*(B[sb,c_]!=''))
    WM=WM.reshape(na,NB,-1);WR=WM.copy();WM=gaussian_filter1d(gaussian_filter1d(WM,2.5,axis=0,mode='nearest'),2.5,axis=1,mode='wrap');eg=np.clip((np.arange(na)-(na-8))/6,0,1)[:,None,None];WM=(WM*(1-eg)+WR*eg).reshape(nv,-1)
    k4=np.argsort(-WM,1)[:,:W.shape[1]];ww=np.take_along_axis(WM,k4,1);ww/=ww.sum(1)[:,None]+1e-12;bb=np.array(keys,dtype=object)[k4]
    fb=fr.ravel();mj=fb[f].sum(1)>=2;idx=np.where(mj[:,None],f,f+nv);us9,iv=np.unique(idx,return_inverse=True);F_=us9<nv;src=us9%nv;u1=np.where(F_[:,None],np.stack([uf.ravel(),ry.ravel()],1)[src],np.stack([ub.ravel(),ry.ravel()],1)[src])/[WW,H];u2=np.stack([us_.ravel(),ry.ravel()],1)[src]/[WW,H];tc=np.where(fb[src]==F_,tt.ravel()[src],np.where(tt.ravel()[src]>.9,1,0));q=o.setdefault('cloth@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(q['v'])//3
    for k_,x in(('v',v[src].round(5)),('n',n[src].round(4)),('u',u1.round(5)),('u2',u2.round(5)),('c',np.stack([tc,ao.ravel()[src],np.ones(len(src))],1).round(3)),('i',iv.reshape(-1,3)+k0),('b',bb[src]),('w',ww[src].round(4))): q[k_]=list(q[k_])+np.asarray(x).ravel().tolist()
    print('허리 통 새로 세움: 높이 %.0f~%.0fmm, 점 %d'%(yB*1000,yT*1000,nv));return 1
def chinsoft():   # 턱 끝 둥글리기: 45도에서 턱이 상자처럼 각지거나 뾰족하지 않게, 턱 끝 둘레만 매끈하게 펴고 살짝 들인다(입술·볼은 그대로)
    k0=C_.get('chin_soft',1. if RC.get('sex')=='f' else 0.)
    if not k0: return
    q=o['face'];v=np.array(q['v'],float).reshape(-1,3);f=np.array(q['i'],int).reshape(-1,3);ey=np.array(o['eye']['v'],float).reshape(-1,3);ec=ey.mean(0);sp=np.ptp(ey[:,0]);us=np.unique(f);c=us[(np.abs(v[us,0]-ec[0])<.010)&(v[us,1]<ec[1]-.55*sp)&(v[us,1]>ec[1]-1.9*sp)]
    if len(c)<10: return
    zf=v[c,2].max();low=c[v[c,2]>zf-.035];tip=np.array([ec[0],v[low,1].min(),zf-.010])
    _,wd=np.unique(v.round(5),axis=0,return_inverse=True);wd=wd.ravel();n=wd.max()+1;X=np.zeros((n,3));X[wd]=v;g=wd[f];e=np.concatenate([g[:,[0,1]],g[:,[1,2]],g[:,[2,0]]]);e=np.r_[e,e[:,::-1]];A=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)).tocsr();A.data[:]=1;dg=np.maximum(np.asarray(A.sum(1)).ravel(),1)
    r=sp*C_.get('chin_r',.62);d=(X-tip)/np.array([r*1.25,r*.80,r*1.1]);t=np.clip(1-np.linalg.norm(d,axis=1),0,1);t=t*t*(3-2*t)*k0;X0=X.copy()
    for _ in range(int(C_.get('chin_it',60))): X=X+(A@X/dg[:,None]-X)*(.6*np.minimum(t*1.6,1))[:,None]
    X[:,2]-=C_.get('chin_back',.006)*t;
    hx9=np.abs(X[:,0]-ec[0])/sp;ss=lambda z,a_,b_:(lambda q_:q_*q_*(3-2*q_))(np.clip((z-a_)/(b_-a_),0,1));dy9=(ec[1]-X[:,1])/sp;fr9=np.clip((X[:,2]-(zf-.55*sp))/(.25*sp),0,1)   # 입 옆살 누르기: 45도에서 입 바깥으로 볼이 볼록 나오지 않게 입꼬리 바깥을 뒤로 감아 준다
    m9=ss(hx9,.06,.34)*(1-ss(hx9,.50,.88))*np.exp(-((dy9-.76)/np.where(dy9<.76,.20,.27))**2)*fr9;X[:,2]-=C_.get('mouth_wrap',.085)*sp*m9;X[:,0]-=np.sign(X[:,0]-ec[0])*C_.get('mouth_slim',.020)*sp*m9
    t2=np.clip(m9*1.5,0,1)*ss(hx9,.24,.36)
    for _ in range(25): X=X+(A@X/dg[:,None]-X)*(.5*t2)[:,None]
    t=np.maximum(t,m9);mv=np.linalg.norm(X-X0,axis=1).max();q['v']=X[wd].round(5).ravel().tolist()
    hit=t[wd]>0;nn=np.zeros((n,3));fn=np.cross(X[g[:,1]]-X[g[:,0]],X[g[:,2]]-X[g[:,0]]);[np.add.at(nn,g[:,k_],fn) for k_ in range(3)];nn/=np.linalg.norm(nn,axis=1)[:,None]+1e-12;N0=np.array(q['n'],float).reshape(-1,3);sg=np.sign((nn[wd]*N0).sum(1).sum());mx=np.clip(t[wd]*3,0,1)[:,None];Nn=N0*(1-mx)+nn[wd]*sg*mx;Nn/=np.linalg.norm(Nn,axis=1)[:,None]+1e-12;q['n']=np.where(hit[:,None],Nn,N0).round(4).ravel().tolist();print('턱 끝 둥글림: 최대 %.0fmm'%(mv*1000))
def cheekclean():   # 볼 정리: 앞 그림과 옆 그림이 만나는 볼·턱의 밝기와 색을 서로 맞추고(얼룩·경계 없앰), 입꼬리 옆 잔선을 피부로 고른다
    if not C_.get('cheek_clean',RC.get('sex')=='f'): return
    q=o['face'];img=cv2.imread(OUT+'face.png');hh,ww=img.shape[:2];lab=cv2.cvtColor(img,cv2.COLOR_BGR2LAB).astype(np.float32);v=np.array(q['v'],float).reshape(-1,3);f=np.array(q['i'],int).reshape(-1,3);u1=np.array(q['u'],float).reshape(-1,2)*[ww,hh];u2=np.array(q['u2'],float).reshape(-1,2)*[ww,hh];c0=np.array(q['c'],float).reshape(-1,3)[:,0]
    ey=np.array(o['eye']['v'],float).reshape(-1,3);ec=ey.mean(0);sp=np.ptp(ey[:,0]);us=np.zeros(len(v),bool);us[f]=True;rg=us&(v[:,1]<ec[1]-.16*sp)&(v[:,1]>ec[1]-1.35*sp)&(v[:,2]>ec[2]-1.1*sp)
    cen=rg&(np.abs(v[:,0]-ec[0])<.5*sp)&(c0>.9);S0=lab[u1[cen,1].astype(int).clip(0,hh-1),u1[cen,0].astype(int).clip(0,ww-1)];sk=np.median(S0,0)
    skin=((np.hypot(lab[...,1]-sk[1],lab[...,2]-sk[2])<13)&(lab[...,0]>sk[0]-75)).astype(np.float32);skin=cv2.erode(skin,np.ones((5,5)))
    def blur(x,m,s_): k=max(1,int(s_/4));a=cv2.resize((x*m[...,None]).astype(np.float32),(ww//k,hh//k),interpolation=cv2.INTER_AREA);b=cv2.resize(m,(ww//k,hh//k),interpolation=cv2.INTER_AREA);a=cv2.GaussianBlur(a,(0,0),s_/k);b=cv2.GaussianBlur(b,(0,0),s_/k);return cv2.resize(a/np.maximum(b,1e-3)[...,None],(ww,hh),interpolation=cv2.INTER_LINEAR),cv2.resize(b,(ww,hh))
    ppm=np.ptp(u1[cen,0])/max(np.ptp(v[cen,0]),1e-6);lo,cv=blur(lab,skin,ppm*.0035);sa=lambda A,p:A[p[:,1].astype(int).clip(0,hh-1),p[:,0].astype(int).clip(0,ww-1)];i=np.where(rg)[0];F1,F2=sa(lo,u1[i]),sa(lo,u2[i]);m1,m2=sa(cv,u1[i])>.35,sa(cv,u2[i])>.35;w1=np.clip(c0[i],0,1)*m1;w2=(1-np.clip(c0[i],0,1))*m2;ok=(w1+w2)>.05
    if ok.sum()<200: return
    T=(F1*w1[:,None]+F2*w2[:,None])/np.maximum(w1+w2,1e-3)[:,None];j=i[ok];T=T[ok];tr=cKDTree(v[j]);_,wd=np.unique(v[j].round(4),axis=0,return_index=True);B0=v[j][wd];nb=cKDTree(B0).query(v[j],k=min(400,len(B0)));g=np.exp(-(nb[0]/(.24*sp))**2);Tw=T[wd];lum=Tw[:,0]
    g=g*np.clip((lum[nb[1]]-np.percentile(lum,12))/12+.15,.15,1);Ts=(Tw[nb[1]]*g[...,None]).sum(1)/g.sum(1)[:,None]   # 둘레 피부의 고른 색(어두운 얼룩은 덜 센다)
    kL=C_.get('cheek_even',.75);D=(Ts-T)*[kL,kL,kL];T2=T+D
    for uu,FF,mm in((u1,F1,m1),(u2,F2,m2)):   # 그림마다 목표 색과의 차이를 부드럽게 더한다
        kk=ok&mm;p_=uu[i[kk]];d=T2[mm[ok]]-FF[kk];s8=8;H8,W8=hh//s8+1,ww//s8+1;A=np.zeros((H8,W8,3),np.float32);N_=np.zeros((H8,W8),np.float32);r,c=(p_[:,1]/s8).astype(int).clip(0,H8-1),(p_[:,0]/s8).astype(int).clip(0,W8-1);np.add.at(A,(r,c),d.clip(-45,45));np.add.at(N_,(r,c),1.);n1=(N_>0).astype(np.float32);A/=np.maximum(N_,1)[...,None];sg=ppm*.0045/s8;A=cv2.GaussianBlur(A,(0,0),sg);n2=cv2.GaussianBlur(n1,(0,0),sg);cvr=np.clip(n2/.25,0,1);cvr=cv2.GaussianBlur(cvr,(0,0),sg);A=cv2.resize(A/np.maximum(n2,.05)[...,None]*cvr[...,None],(ww,hh),interpolation=cv2.INTER_LINEAR);lab+=A*cv2.GaussianBlur(skin,(0,0),3)[...,None]
    # 입꼬리: 입술 양끝 바깥의 잔선을 지운다
    mc=u1[cen];x0,x1,y0_,y1_=int(mc[:,0].min()),int(mc[:,0].max()),int(mc[:,1].min()),int(mc[:,1].max());lp=((lab[...,1]>sk[1]+6)&(lab[...,0]<sk[0]-8)).astype(np.uint8);z=np.zeros_like(lp);z[y0_:y1_,x0:x1]=lp[y0_:y1_,x0:x1];z=cv2.morphologyEx(z,cv2.MORPH_OPEN,np.ones((5,5)));z=cv2.morphologyEx(z,cv2.MORPH_CLOSE,np.ones((15,15)));n,l,st,ce=cv2.connectedComponentsWithStats(z);xm=(x0+x1)/2;cand=[k for k in range(1,n) if abs(ce[k][0]-xm)<.12*(x1-x0) and st[k,2]>1.6*st[k,3]]
    if cand:
        k=max(cand,key=lambda k:st[k,4]);lx,ly,lw,lh=st[k,:4];lip=cv2.dilate((l==k).astype(np.uint8),np.ones((7,7)));yy,xx=np.mgrid[0:hh,0:ww];wt_9=np.zeros((hh,ww),np.float32)
        for cx_,g_ in((lx,-1),(lx+lw,1)):
            row=np.where(l[:,min(max(cx_+(3 if g_<0 else -4),0),ww-1)]==k)[0];cy=row.mean() if len(row) else ly+lh*.45;e=np.hypot((xx-(cx_+g_*.17*lw))/(.21*lw),(yy-cy)/(.24*lw));wt_9=np.maximum(wt_9,np.clip((1-e)*2.2,0,1).astype(np.float32))
        free=(1-lip)*(lab[...,0]>sk[0]-40);sm_,_=blur(lab,(free*skin).astype(np.float32),lw*.055);wt_9*=1-cv2.GaussianBlur(lip.astype(np.float32),(0,0),2.5);rng=np.random.default_rng(5);gr=cv2.GaussianBlur(rng.normal(0,1,(hh,ww)).astype(np.float32),(0,0),1.3)*3.;sm_[...,0]+=gr;lab=lab*(1-wt_9[...,None])+sm_*wt_9[...,None];print('입꼬리 잔선 정리: 입술 너비 %d칸'%lw)
    cv2.imwrite(OUT+'face.png',cv2.cvtColor(lab.clip(0,255).astype(np.uint8),cv2.COLOR_LAB2BGR));print('볼 색 맞춤: 최대 %.0f, 평균 %.1f 밝기'%(np.abs(D[:,0]).max(),np.abs(D[:,0]).mean()))
def seat9(v):   # 땋은 머리를 앞으로 옮긴 만큼 머리통 뒷면(머리카락)을 다시 눌러, 리본과 땋은 결이 파묻히지 않고 반쯤 드러나게 한다
    hh=np.array(o['hair']['v'],float).reshape(-1,3);ys=np.linspace(v[:,1].min(),v[:,1].max(),40);z=[];w=[]
    for y_ in ys:
        q=v[np.abs(v[:,1]-y_)<.018];ok=len(q)>6;z.append((np.percentile(q[:,2],8)+np.percentile(q[:,2],92))/2 if ok else np.nan);w.append(np.percentile(np.abs(q[:,0]-np.median(q[:,0])),92) if ok else np.nan)
    z,w=np.array(z),np.array(w);g=~np.isnan(z)
    if g.sum()<9: return
    zt=np.interp(hh[:,1],ys[g],gaussian_filter1d(z[g],1.5,mode='nearest'));wt=np.interp(hh[:,1],ys[g],w[g]);f=np.clip(1-(np.abs(hh[:,0]-np.median(v[:,0]))-wt)/.055,0,1);f=f*f*(3-2*f)
    d=np.clip(zt+.004-hh[:,2],0,.14)*f*(hh[:,1]>v[:,1].min()-.01)*(hh[:,2]<J['head'][2]+.02);hh[:,2]+=d;o['hair']['v']=hh.round(5).ravel().tolist();print('머리 뒷면 다시 누름: 최대 %.0fmm'%(d.max()*1000))
def ribbonfit():   # 리본 맞추기: 몸 원화 뒤·옆 그림에서 리본(머리 둘레의 천색)을 찾아, 땋은 머리를 그 크기·자리에 맞춘다
    f9=[OUT+x for x in('braid.png',) if os.path.exists(OUT+x)]
    if 'braid' not in o or not f9: return
    q=o['braid'];v=np.array(q['v'],float).reshape(-1,3);u=np.array(q['u'],float).reshape(-1,2);t=cv2.cvtColor(cv2.imread(f9[0]),cv2.COLOR_BGR2RGB);px=t[(u[:,1]%1*(t.shape[0]-1)).astype(int),(u[:,0]%1*(t.shape[1]-1)).astype(int)].astype(float);blue=(px[:,2]>px[:,0]+14)&(px[:,2]>px[:,1]+6);top=v[:,1].max();rb=blue&(v[:,1]>top-.45*np.ptp(v[:,1]))
    if rb.sum()<30: print('리본: 모델에서 못 찾음',rb.sum());return
    HT=y1-y0;A=im.astype(float);bm=(A[...,2]>A[...,0]+14)&(A[...,2]>A[...,1]+6);rr=slice(int(y0),int(y0+.125*HT));R={}
    for k_,c0 in(('b',cb),('r',None)):
        m=np.zeros_like(bm);m[rr]=(bm&masks[k_])[rr];m=cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)));yy,xx=np.where(m>0)
        if len(yy)<60: print('리본: 원화에서 못 찾음',k_,len(yy));return
        R[k_]=(np.percentile(xx,1.5),np.percentile(xx,98.5),np.percentile(yy,1.5),np.percentile(yy,98.5))
    X0,X1,Y0,Y1=R['b'];w=(X1-X0)/FR/SC;h=(Y1-Y0)/SC;mx,my=-((X0+X1)/2-cb)/FR/SC,YB+(y1-(Y0+Y1)/2)/SC;mz=((R['r'][0]+R['r'][1])/2-CS)/FR/SC;B=v[rb];lo,hi=np.percentile(B,2,0),np.percentile(B,98,0);k=float(np.clip((w/(hi[0]-lo[0])+h/(hi[1]-lo[1]))/2,.6,1.15));c=(lo+hi)/2;tip=v[:,1].min();n=np.array([mx,my,mz]);d=n-c;d[0]=np.clip(d[0],-.03,.03);d[1]=np.clip(d[1],-.10,.10);d[2]=np.clip(d[2],-.05,.10)*C_.get('ribbon_fwd',.0);P=c+(v-c)*k+d
    low=P[:,1]<c[1]+d[1]-h/2;bt=c[1]+d[1]-h/2;t2=P[:,1].min();P[low,1]=bt+(P[low,1]-bt)*(bt-tip)/max(bt-t2,1e-3) if k<1 else P[low,1];q['v']=P.round(5).ravel().tolist();seat9(P);print('리본 맞춤: 크기 %.2f배, 옮김 x%+.0f y%+.0f z%+.0fmm'%(k,*(d*1000)))
def headmatch():   # 머리 크기를 몸 원화에 맞추기: 앞모습 머리 너비(귀·머리숱 포함)를 원화와 모델에서 재서 목 위만 고르게 줄이거나 키운다. 목은 부드럽게 이어진다
    HT=y1-y0;rc9=int(y1-(J['neck_01'][1]+.05-YB)*SC);m=masks['f'];wa9=[np.ptp(np.where(m[r])[0]) for r in range(y0,rc9) if m[r].sum()>10];hk=[k_ for k_ in('face','hair') if k_ in o];hv=np.concatenate([np.array(o[k_]['v'],float).reshape(-1,3) for k_ in hk]);yc=J['neck_01'][1]+.05
    wm=[];tp=hv[:,1].max()
    for a in np.linspace(yc,tp,40)[:-1]:
        q=hv[(hv[:,1]>=a)&(hv[:,1]<a+(tp-yc)/39)]
        if len(q)>20: wm.append(np.ptp(q[:,0])*FR*SC)
    k=float(np.percentile(wa9,90)/np.percentile(wm,90));dy9=0.;c=np.asarray(J['head'],float)
    try:   # 눈 높이와 눈 사이를 몸 원화에서 직접 잰다: 올림머리처럼 머리숱이 커도 얼굴 자리가 밀리지 않게
        r9=slice(y0-4 if y0>4 else 0,y0+int(.20*HT));cx9=int(cf);w9=int(.085*HT);S9=6;a9=cv2.resize(im[r9,cx9-w9:cx9+w9].astype(np.uint8),None,fx=S9,fy=S9,interpolation=cv2.INTER_CUBIC);f9=cv2.resize(masks['f'][r9,cx9-w9:cx9+w9].astype(np.uint8),None,fx=S9,fy=S9)>0;e9,l9,r_9,_=sheets.eyes(a9,f9);ey=np.array(o['eye']['v'],float).reshape(-1,3);me=(ey[ey[:,0]>0][:,0].mean()-ey[ey[:,0]<0][:,0].mean())*FR*SC;ke=(r_9-l9)/S9/me
        if .8<ke<1.25: k=k*.45+ke*.55;yt9=YB+(y1-(r9.start+e9/S9))/SC;dy9=float(np.clip(yt9-(c[1]+(ey[:,1].mean()-c[1])*float(np.clip(k,.86,1.06))),-.04,.045));print('눈 맞춤: 눈 사이 %.2f배, 높이 %+.0fmm'%(ke,dy9*1000))
    except Exception as x9: print('눈 맞춤 건너뜀',x9)
    k=float(np.clip(k*C_.get('head_bias',1.),.86,1.06))
    for m_ in('face','hair','eye','brow','lock','braid'):
        if m_ not in o: continue
        q=o[m_];v=np.array(q['v'],float).reshape(-1,3);t=np.clip((v[:,1]-(c[1]-.05))/.07,0,1);t=t*t*(3-2*t)
        if m_ in('hair','eye','brow'): t=np.maximum(t,.0)
        q['v']=(c+(v-c)*(1-(1-k)*t)[:,None]+np.stack([0*t,dy9*t,0*t],1)).round(5).ravel().tolist()
    print('머리 크기 맞춤: %.2f배'%k)
def chestloft():   # 가슴·등 새로 세우기: 깃 밑부터 허리 통까지 원화 앞·뒤 윤곽과 몸통 깊이로 한 통을 만들고 원화를 입힌다(끈·깃 둘레에서 천이 찢기거나 구멍이 나지 않게). 팔 쪽은 어깨 관절에서 끊고 팔 통이 덮는다
    HT=y1-y0;rowY=lambda r:YB+(y1-r)/SC;h_=cv2.cvtColor(art,cv2.COLOR_RGB2HSV).astype(float);au=(h_[...,0]*2>28)&(h_[...,0]*2<54)&(h_[...,1]/255>.50)&(h_[...,2]/255>.35);GL=cv2.GaussianBlur(cv2.morphologyEx(au.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3))).astype(np.float32),(0,0),1.2)
    def runs(a): e=np.where(np.diff(np.r_[0,a.astype(int),0]))[0].reshape(-1,2);return [x for x in e if x[1]-x[0]>6]
    def mid(m,r,c0):
        q=runs(m[r]);q=[x for x in q if x[0]<=c0<=x[1]];return q[0] if q else None
    rt9,rb9_,hw9,zb9,zf9=measure_collar();rt9=int(rt9);ec9=[]
    for r in range(rt9-5,rt9+int(.022*HT)):   # 깃 윗단: 목 양옆 가장자리 색이 살에서 깃으로 가장 크게 바뀌는 줄
        e9=mid(masks['f'],r,cf);ec9.append(np.mean([im[r,int(e9[0])+k_].astype(float) for k_ in(4,5,6)]+[im[r,int(e9[1])-k_].astype(float) for k_ in(4,5,6)],0) if e9 is not None else np.zeros(3))
    ec9=np.array(ec9);dc9=np.array([np.linalg.norm(ec9[k_+2]-ec9[k_-2]) if 2<=k_<len(ec9)-2 else 0 for k_ in range(len(ec9))]);bg9=int(np.where(dc9>.55*dc9.max())[0][-1]);lu9=ec9.sum(1);tc9=int(np.argmax(lu9[:bg9+1]));top=rt9-5+max(2*tc9-bg9,0) if bg9-tc9<10 else rt9-5+bg9;top=top+C_.get('chest_top',1);rb9_=int(rb9_);pr=int(y1-(J['pelvis'][1]+.04-YB)*SC);bot=None
    for r in range(pr,top,-1):
        if len(runs(masks['f'][r]))<3 or len(runs(masks['b'][r]))<3: bot=r+12;break
    if bot is None or bot-top<.06*HT: print('가슴 통: 범위를 못 잡아 그대로 둠',top,bot);return 0
    xl=(abs(J['upperarm_l'][0]-J['upperarm_r'][0])/2+C_.get('chest_out',.030))*FR*SC
    R=np.arange(top,bot+1);E=[]
    for r in R:
        cl_=lambda e,c0:None if e is None else (max(e[0],c0-xl),min(e[1],c0+xl));a,b,q=cl_(mid(masks['f'],r,cf),cf),cl_(mid(masks['b'],r,cb),cb),runs(masks['r'][r]);E.append([*(a if a is not None else (np.nan,)*2),*((q[0][0],q[-1][1]) if q else (np.nan,)*2),*(b if b is not None else (np.nan,)*2)])
    E=np.array(E,float);wd=E[:,1]-E[:,0];jump=np.r_[False,np.abs(np.diff(wd))>.03*HT]
    E[jump]=np.nan;E=np.stack([gaussian_filter1d(np.interp(R,R[~np.isnan(e)],e[~np.isnan(e)]),1.8,mode='nearest') for e in E.T],1);rr=np.linspace(0,len(R)-1,max(40,int((bot-top)/2.2)));E=np.stack([np.interp(rr,np.arange(len(R)),e) for e in E.T],1);rw=top+rr;NA=len(rr);Y=rowY(rw);NB=120
    xa,xb=(E[:,0]-cf)/FR/SC,(E[:,1]-cf)/FR/SC;za,zb=(E[:,2]-CS)/FR/SC,(E[:,3]-CS)/FR/SC;xc=(xa+xb)/2
    # 옆 그림은 팔·손이 몸 밖으로 나올 수 있다: 지금 모델 몸통 깊이에서 크게 벗어나지 않게
    bodv=V[np.isin(M,('cuirass','cloth','tabard','leather','blue'))&(wa['l']<.25)&(wa['r']<.25)&(np.abs(V[:,0])<xl/FR/SC)]
    for k in range(NA):
        w_=np.abs(bodv[:,1]-Y[k])<.02
        if w_.sum()>10: z0,z1=np.percentile(bodv[w_][:,2],[1,99]);za[k]=z0-.004;zb[k]=z1+.004
    cb9=np.clip((rw-rb9_)/(.030*HT),0,1);cb9=cb9*cb9*(3-2*cb9);za=za*cb9+(zb9-.002)*(1-cb9);zb=zb*cb9+(zf9+.002)*(1-cb9)   # 깃은 옆 그림에서 잰 앞뒤 깊이로
    za,zb=gaussian_filter1d(za,4,mode='nearest'),gaussian_filter1d(zb,4,mode='nearest');zc=gaussian_filter1d((za+zb)/2,NA/10,mode='nearest');th=np.linspace(0,2*np.pi,NB,endpoint=False);ex=2/C_.get('chest_square',2.3);sx,cz=np.sin(th),np.cos(th);ux=np.sign(sx)*np.abs(sx)**ex;uz=np.sign(cz)*np.abs(cz)**ex
    X=xc[:,None]+ux[None]*((xb-xa)/2)[:,None];Z=zc[:,None]+np.where(uz[None]>0,uz[None]*(zb-zc)[:,None],uz[None]*(zc-za)[:,None]);P=np.stack([X,np.repeat(Y[:,None],NB,1),Z],-1)
    def nrm(P): a=np.roll(P,-1,1)-np.roll(P,1,1);b=np.gradient(P,axis=0);n=np.cross(a,b);n/=np.linalg.norm(n,axis=2)[...,None]+1e-9;o_=P-np.stack([xc[:,None]+0*X,P[...,1],zc[:,None]+0*X],-1);return n*np.sign((n*o_).sum())
    N_=nrm(P);ins=lambda x,a,b:(a+b)/2+(x-(a+b)/2)*np.maximum(1-6./((b-a)/2),.5);ry=np.repeat(rw[:,None],NB,1);uf=ins(cf+X*FR*SC,E[:,[0]],E[:,[1]]);ub=ins(cb-X*FR*SC,E[:,[4]],E[:,[5]]);us_=CS+Z*FR*SC
    fr=N_[...,2]>=0;tt=np.clip((np.abs(N_[...,2])-.18)/.12,0,1);tt=np.maximum(tt,np.clip((ry-rb9_)/6.+1,0,1));   # 깃 옆은 옆 그림으로(팔이 가리지 않는 높이까지만)
    tt=gaussian_filter1d(tt,1.5,axis=0,mode='nearest')
    gs=lambda x:smp(GL[...,None],x.ravel(),ry.ravel()).reshape(NA,NB);P=P+N_*(.0045*gaussian_filter1d(np.where(fr,gs(uf),gs(ub))*tt+gs(us_)*(1-tt),.7,axis=1,mode='wrap'))[...,None];N_=nrm(P)
    lb9=cv2.cvtColor(im.astype(np.uint8),cv2.COLOR_RGB2LAB).astype(float);sk_9=cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float);KM=min(int(C_.get('notch',.070)*HT/(rw[1]-rw[0])),NA//3);KN=int(.030*HT/(rw[1]-rw[0]));FN=cz>.45   # 앞 트임은 깊게까지 본다   # 깃 윗선: 각도마다 살·머리색이 끝나고 깃이 시작되는 줄에서 끊는다
    px9=np.where(tt[...,None]>.5,np.where(fr[...,None],smp(lb9,uf.ravel(),ry.ravel()).reshape(NA,NB,3),smp(lb9,ub.ravel(),ry.ravel()).reshape(NA,NB,3)),smp(lb9,us_.ravel(),ry.ravel()).reshape(NA,NB,3))[:KM]
    sk0=np.median(px9[0][np.hypot(px9[0][:,1]-sk_9[1],px9[0][:,2]-sk_9[2])<22],0) if (np.hypot(px9[0][:,1]-sk_9[1],px9[0][:,2]-sk_9[2])<22).any() else sk_9;tr0=cv2.cvtColor(np.uint8([[PAL['trim']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float) if 'trim' in PAL else None;ds9=np.hypot(px9[...,1]-sk0[1],px9[...,2]-sk0[2]);pass;bad9=(ds9<C_.get('collar_skin',12.))|((px9[...,0]<75)&(px9[...,2]>126));g9=~bad9;g9=g9&np.r_[g9[1:],g9[-1:]]&np.r_[g9[2:],g9[-2:]]
    st9=np.where(g9.any(0),g9.argmax(0),-1).astype(float);okc=(st9>=0)
    if okc.sum()>NB*.3:
        md9=np.median(st9[okc&~FN]) if (okc&~FN).any() else np.median(st9[okc]);okc&=(np.abs(st9-md9)<KN*.45)|(FN&(st9>=md9-KN*.45));st9=np.interp(np.arange(NB*3),np.where(np.tile(okc,3))[0],np.tile(st9,3)[np.tile(okc,3)])[NB:2*NB]
        from scipy.ndimage import median_filter
        rw9_=median_filter(st9,3,mode='wrap')+1;st9=gaussian_filter1d(median_filter(st9,7,mode='wrap'),C_.get('collar_smooth',2.6),mode='wrap')+1;ds_9=np.where(FN,0,(rw9_-st9).clip(-KN*.6,KN*.6));ds_9=gaussian_filter1d(ds_9,.6,mode='wrap');T9=C_.get('collar_trim',.0066)*HT/(rw[1]-rw[0]);dx9=np.maximum(np.hypot(np.roll(P[0,:,0],-1)-np.roll(P[0,:,0],1),np.roll(P[0,:,2],-1)-np.roll(P[0,:,2],1)),1e-4)*SC/(rw[1]-rw[0]);sl9=np.abs(np.roll(st9,-1)-np.roll(st9,1))/dx9;st9=np.maximum(st9-(T9*np.sqrt(1+np.minimum(sl9,1.6)**2)+1 if tr0 is not None else 0),0);st9=gaussian_filter1d(st9,1.3,mode='wrap')   # 살색과 닮은 연한 테두리는 천 윗선에서 테두리 두께만큼 올려 잡는다
        if np.median(st9)>.6:
            for b in range(NB):
                e_=int(np.ceil(st9[b]))
                f9_=e_-st9[b]
                for arr in(P,N_,uf,ub,us_,ry,tt): arr[:e_,b]=arr[e_,b]*(1-f9_)+arr[max(e_-1,0),b]*f9_
            fd9=np.clip(1-(np.arange(NA)[:,None]-st9[None])/max(KN*1.3,1),0,1);fd9=fd9*fd9*(3-2*fd9);ry=ry+ds_9[None]*fd9*(rw[1]-rw[0])   # 앞·옆 그림의 깃 테두리 높이가 달라 생기는 계단을 없앤다: 그림 줄을 깃 윗선에 맞춰 민다
            print('깃 윗선 맞춤: 가운데값 %.0f줄'%np.median(st9))
    cap=lambda k,f_,d_:np.stack([xc[k]+(P[k,:,0]-xc[k])*f_,P[k,:,1]+d_,zc[k]+(P[k,:,2]-zc[k])*f_],-1)[None];A_=lambda x:np.concatenate([x[:1]]*3+[x,x[-1:]]);rt_=np.hypot(P[0,:,0]-xc[0],P[0,:,2]-zc[0])[:,None];dr_=np.stack([P[0,:,0]-xc[0],0*P[0,:,0],P[0,:,2]-zc[0]],1)/np.maximum(rt_,1e-6);TK=C_.get('collar_thick',.0075);in1=P[0]-dr_*TK*.45+[0,.0018,0];in2=P[0]-dr_*TK+[0,.0002,0];in3=P[0]-dr_*(TK+.001)-[0,.020,0];TOPN=3   # 깃 두께: 둥근 윗단 → 안쪽 벽
    P=np.concatenate([in3[None],in2[None],in1[None],P,cap(-1,.86,.004)]);N_=A_(N_);N_[0]=-dr_;N_[1]=-dr_*.5+[0,.85,0];N_[2]=dr_*.35+[0,.93,0];ry,uf,ub,us_,tt,fr=map(A_,(ry,uf,ub,us_,tt,fr));na=NA+TOPN+1;ao=np.ones((na,NB));ao[-1]=.45;ao[0]=.38;ao[1]=.80
    v=P.reshape(-1,3);n=N_.reshape(-1,3);nv=len(v);f=[]
    for a in range(na-1):
        for b in range(NB): p_,q_,r_,s_=a*NB+b,a*NB+(b+1)%NB,(a+1)*NB+b,(a+1)*NB+(b+1)%NB;f+=[[p_,q_,s_],[p_,s_,r_]]
    f=np.array(f);gg=(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*n[f].mean(1)).sum();f=f[:,::-1] if gg>0 else f;yT,yB=rowY(top),rowY(bot);armk=ends('l',ARM)+ends('r',ARM)
    ck=[a for kind,i,al in GROUP if kind=='collar' for a in al];ctr=cKDTree(V[np.array(ck)]) if ck else None;XL=xl/FR/SC
    for m_ in list(o):
        if m_ in('face','hair','hand','eye','brow','lock','cape','plume','bow','bow_str','bow_arrow','quiver','arrow','braid') or not len(o[m_]['i']): continue
        q=o[m_];v0=np.array(q['v'],float).reshape(-1,3);b0=np.array(q['b']).reshape(len(v0),-1).astype(str);w0=np.array(q['w'],float).reshape(len(v0),-1);aw=np.where(np.isin(b0,armk),w0,0).sum(1);f0=np.array(q['i'],int).reshape(-1,3);hi_=yT-.006;inn=(aw<.45)&(np.abs(v0[:,0])<XL+.004)&(v0[:,1]<yT+.006)&(v0[:,1]>yB+.010);inn=(inn|((ctr.query(v0)[0]<.0015)&(v0[:,1]>yB))) if ctr is not None else inn;cen=v0[f0].mean(1)
        mine=cKDTree(np.concatenate(ARMV)).query(v0)[0]<3e-4 if ARMV else np.zeros(len(v0),bool)
        if m_.startswith(('cuirass','blue','steel','gold','leather','trim')): inn|=(aw<.5)&(v0[:,1]<yT+.02)&(v0[:,1]>yB+.010)   # 옛 갑옷·끈·금테는 어깨로 삐져나온 것까지 걷는다
        inn&=~mine;kl=(inn[f0].sum(1)>=(1 if m_ in('cloth','cloth@') else 2))&~mine[f0].any(1)
        if kl.any(): sub(q,~kl)
    src_=np.where(np.isin(M,('cloth','tabard','cuirass','blue'))&(wa['l']<.1)&(wa['r']<.1))[0];d_,ix=cKDTree(V[src_]).query(v,k=6);w9=1/(d_+.004);keys=sorted({x for a in ix.ravel() for x in B[src_[a]] if x});col={k_:j for j,k_ in enumerate(keys)};WM=np.zeros((nv,len(keys)))
    for t in range(6):
        sb=src_[ix[:,t]]
        for c_ in range(B.shape[1]): np.add.at(WM,(np.arange(nv),[col.get(x,0) for x in B[sb,c_]]),W[sb,c_]*w9[:,t]*(B[sb,c_]!=''))
    WM=WM.reshape(na,NB,-1);WR=WM.copy();WM=gaussian_filter1d(gaussian_filter1d(WM,2.5,axis=0,mode='nearest'),2.5,axis=1,mode='wrap');eg=np.zeros(na)[:,None,None];WM=(WM*(1-eg)+WR*eg).reshape(nv,-1)
    k4=np.argsort(-WM,1)[:,:W.shape[1]];ww=np.take_along_axis(WM,k4,1);ww/=ww.sum(1)[:,None]+1e-12;bb=np.array(keys,dtype=object)[k4]
    fb=fr.ravel();mj=fb[f].sum(1)>=2;idx=np.where(mj[:,None],f,f+nv);us9,iv=np.unique(idx,return_inverse=True);F_=us9<nv;src=us9%nv;u1=np.where(F_[:,None],np.stack([uf.ravel(),ry.ravel()],1)[src],np.stack([ub.ravel(),ry.ravel()],1)[src])/[WW,H];u2=np.stack([us_.ravel(),ry.ravel()],1)[src]/[WW,H];tc=np.where(fb[src]==F_,tt.ravel()[src],np.where(tt.ravel()[src]>.9,1,0));q=o.setdefault('cloth@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(q['v'])//3
    for k_,x in(('v',v[src].round(5)),('n',n[src].round(4)),('u',u1.round(5)),('u2',u2.round(5)),('c',np.stack([tc,ao.ravel()[src],np.ones(len(src))],1).round(3)),('i',iv.reshape(-1,3)+k0),('b',bb[src]),('w',ww[src].round(4))): q[k_]=list(q[k_])+np.asarray(x).ravel().tolist()
    a9=masks['f'];hw_9=np.array([a9[r_,int(cf)-90:int(cf)+90].sum()/2 for r_ in range(rt9-int(.045*HT),rt9)],float);NKW=float(hw_9.min())/SC/FR*C_.get('neck_width',1.02);print('원화 목 반폭 %.0fmm'%(NKW*1000))
    ang=lambda x,z:np.arctan2(x,z)   # 목은 깃 안쪽으로: 깃보다 굵은 목이 옆으로 삐져나오지 않게 깃 높이에서 모으고 위로 갈수록 풀어 준다
    for m_ in('face','cloth#'):
        if m_ not in o: continue
        q=o[m_];v0=np.array(q['v'],float).reshape(-1,3);k_=np.where((v0[:,1]<yT+.085)&(v0[:,1]>yB))[0]
        if not len(k_): continue
        ri=np.clip(np.interp(-v0[k_,1],-Y,np.arange(NA)),0,NA-1).astype(int);ring=P[TOPN:-1][ri];cx=np.stack([xc[ri],zc[ri]],1);d=v0[k_][:,[0,2]]-cx;r0=np.hypot(*d.T);rr_=np.hypot(ring[:,:,0]-cx[:,[0]],ring[:,:,2]-cx[:,[1]]);ra=ang(ring[:,:,0]-cx[:,[0]],ring[:,:,2]-cx[:,[1]]);da=np.abs((ra-ang(d[:,0],d[:,1])[:,None]+np.pi)%(2*np.pi)-np.pi);lim=rr_[np.arange(len(k_)),da.argmin(1)]*.88;up=np.clip((v0[k_,1]-yT)/.045,0,1);up=up*up*(3-2*up);rk9=np.minimum(np.where(up<1,lim*(1-up)+np.maximum(lim,NKW)*up,np.inf),NKW*(1+.0*r0));hi9=np.clip((v0[k_,1]-yT-.040)/.045,0,1);hi9=hi9*hi9*(3-2*hi9);lm=np.minimum(r0,rk9)*(1-hi9)+r0*hi9;sc=lm/np.maximum(r0,1e-6);front=(d[:,1]>0)&(v0[k_,1]>yT+.012);sc=np.where(front,1-(1-sc)*np.clip(1-d[:,1]/.05,0,1),sc)
        dn=np.clip((yT-.004-v0[k_,1])/C_.get('neck_flare',.045),0,1);dn=dn*dn*(3-2*dn);sc=sc*(1-dn)+np.maximum(sc,lim/.88*.955/np.maximum(r0,1e-6))*dn   # 깃 속: 아래로 갈수록 깃 안쪽 벽까지 퍼져 트임 사이로 빈틈이 보이지 않는다
        v0[k_,0]=cx[:,0]+d[:,0]*sc;v0[k_,2]=cx[:,1]+d[:,1]*sc;q['v']=v0.round(5).ravel().tolist()
        if m_=='face':   # 목 밑 그늘: 깃 윗선 바로 위 살을 은은하게 어둡게 해 목과 깃이 또렷이 나뉜다
            ty=P[TOPN,:,1];tb=ty[da.argmin(1)];hg=v0[k_,1]-tb;cq=np.array(q['c'],float).reshape(-1,3);cq[k_,1]*=1-C_.get('collar_shade',.42)*np.exp(-(np.maximum(hg,0)/.011)**1.3);q['c']=cq.round(3).ravel().tolist()
        bq=np.array(q['b'],object).reshape(len(v0),-1);wq=np.array(q['w'],float).reshape(len(v0),-1);kt=cKDTree(v).query(v0[k_])[1];mx=np.clip((v0[k_,1]-yT+.012)/.05,0,1);mx=mx*mx*(3-2*mx);ns=wq.shape[1]   # 깃 높이의 목은 깃과 같은 뼈 무게로(고개를 돌려도 깃을 뚫지 않게), 위로 갈수록 제 무게로
        for a_,i_,t_ in zip(k_,kt,mx):
            dw={}
            for kk,wv in list(zip(bb[i_],ww[i_]*(1-t_)))+list(zip(bq[a_],wq[a_]*t_)):
                if wv>0: dw[kk]=dw.get(kk,0)+wv
            L9=sorted(dw.items(),key=lambda z:-z[1])[:ns];sm=sum(z[1] for z in L9) or 1
            for c_ in range(ns): bq[a_,c_],wq[a_,c_]=(L9[c_][0],L9[c_][1]/sm) if c_<len(L9) else (bq[a_,0],0.)
        q['b']=bq.ravel().tolist();q['w']=wq.round(4).ravel().tolist()
    print('가슴 통 새로 세움: 높이 %.0f~%.0fmm, 점 %d'%(yB*1000,yT*1000,nv));return 1
def tuck():   # 튀어나온 살점 당겨 넣기: 원화와 같은 자세로 놓고, 앞·뒤 원화 윤곽 어느 쪽에도 들지 않는 점을 윤곽 안으로 끌어온다(둘레 점은 부드럽게 따라온다)
    tol=C_.get('tuck_tol',.006)*SC;mf=masks['f'];mb=masks['b'];a1,a2,l1=[float(x) for x in ph[:3]];n_mv=0;far=0.
    X=[];I=[];names=[m_ for m_ in o if m_ not in('face','hair','brow','eye','lock','hand','cape','plume','bow','bow_str','bow_arrow','quiver','arrow','braid') and len(o[m_]['v'])>8]
    al=[];bod=[];arw=[]
    for m_ in names:
        q=o[m_];v=np.array(q['v'],float).reshape(-1,3);b=np.array(q['b']).reshape(len(v),-1).astype(str);w=np.array(q['w'],float).reshape(len(v),-1);ws=lambda ks:np.clip(np.where(np.isin(b,ks),w,0).sum(1),0,1);P=v.copy();an=np.zeros(len(v))
        for s_,g in(('l',1),('r',-1)):
            for c,a,k_ in((J['lowerarm_'+s_],g*a2,ends(s_,LOW)),(J['upperarm_'+s_],g*a1,ends(s_,ARM)),(J['thigh_'+s_],g*l1,ends(s_,('thigh','calf','knee','ankle','foot','ball')))):
                if m_.startswith('tabard') and k_ and c is J['thigh_'+s_]: continue
                t=a*ws(k_);P=rot(P,c,t);an+=t
        X.append(P);al.append(an);I.append(len(v));bod.append(np.maximum(ws(ends('l',LOW)+ends('r',LOW)+['head'])*1.,0));arw.append(ws(ends('l',ARM)+ends('r',ARM)))
    P=np.concatenate(X);an=np.concatenate(al);fx=np.concatenate(bod);ar_=np.concatenate(arw)>.3;V_=np.concatenate([np.array(o[m_]['v'],float).reshape(-1,3) for m_ in names])
    D2=np.full(len(P),1e9);dv=np.zeros((len(P),2));near_=[]
    for mk,c0,sg in((mf,cf,1),(mb,cb,-1)):
        x=c0+sg*P[:,0]*FR*SC;y=y1-(P[:,1]-YB)*SC;r,c=y.round().astype(int).clip(0,H-1),x.round().astype(int).clip(0,WW-1);ins=cv2.erode(mk.astype(np.uint8),np.ones((3,3)))>0;tor=ins.copy();rp=int(y1-(J['pelvis'][1]-.12-YB)*SC)
        for r_ in range(0,rp):   # 몸통 점은 몸통 윤곽만 본다(떨어진 팔 쪽으로 끌려가지 않게)
            e_=np.where(np.diff(np.r_[0,ins[r_].astype(int),0]))[0].reshape(-1,2)
            if len(e_)>1: k_=int(np.argmin([0 if a_<=c0<b_ else min(abs(a_-c0),abs(b_-c0)) for a_,b_ in e_]));tor[r_]=False;tor[r_,e_[k_][0]:e_[k_][1]]=True
        (dd,ii),(dt,it)=edt(~ins,return_indices=True),edt(~tor,return_indices=True);d=np.where(ar_,dd[r,c],dt[r,c]);ex=np.where(ar_,ii[1][r,c],it[1][r,c])-c;ey=np.where(ar_,ii[0][r,c],it[0][r,c])-r;u=d<D2;D2=np.where(u,d,D2);dv[u]=np.stack([sg*ex/SC/FR,-ey/SC],1)[u]
    ok=(fx<.25)&(P[:,1]<J['neck_01'][1]+.02)&(P[:,1]>YB+.03);out=ok&(D2>tol)&(D2<C_.get('tuck_max',.11)*SC)
    if out.sum()>3:
        o_=np.where(out)[0];tr=cKDTree(V_[o_]);d,j=tr.query(V_,k=min(12,len(o_)));g=np.exp(-(d/C_.get('tuck_soft',.014))**2);mv=(dv[o_][j]*g[...,None]).sum(1)/np.maximum(g.sum(1),1e-9)[:,None]*np.clip(g.max(1),0,1)[:,None];mv[o_]=.25*mv[o_]+.75*dv[o_];mv[~ok]=0;ca,sa=np.cos(-an),np.sin(-an);V_[:,0]+=ca*mv[:,0]-sa*mv[:,1];V_[:,1]+=sa*mv[:,0]+ca*mv[:,1];k=0
        for m_,n in zip(names,I): o[m_]['v']=V_[k:k+n].round(5).ravel().tolist();k+=n
        print('튀어나온 점 당겨 넣음 %d점, 가장 먼 곳 %.0fmm'%(out.sum(),D2[out].max()/SC*1000))
def touch(L):   # 콕 집어 고치기: 검사관이 찍은 자리(방향·원화 좌표·크기)만 손본다. 가장자리·폭은 원화 선에 맞추고, 튀는 색은 그 면만 원화 그림으로 다시 칠한다
    a1,a2,l1=[float(x) for x in ph[:3]];skip=('face','hair','brow','eye','lock','hand','cape','plume','bow','bow_str','bow_arrow','quiver','arrow','braid');nm=[m_ for m_ in o if len(o[m_]['v'])>8 and len(o[m_]['i'])];X=[];AN=[];FX=[];AW=[];k=0;FF=[];OW=[];off={}
    for z,m_ in enumerate(nm):
        q=o[m_];v=np.array(q['v'],float).reshape(-1,3);b=np.array(q['b']).reshape(len(v),-1).astype(str);w=np.array(q['w'],float).reshape(len(v),-1);ws=lambda ks:np.clip(np.where(np.isin(b,ks),w,0).sum(1),0,1);P=v.copy();an=np.zeros(len(v))
        for s_,g in(('l',1),('r',-1)):
            for c,a,k_ in((J['lowerarm_'+s_],g*a2,ends(s_,LOW)),(J['upperarm_'+s_],g*a1,ends(s_,ARM)),(J['thigh_'+s_],g*l1,ends(s_,('thigh','calf','knee','ankle','foot','ball')))):
                if m_.startswith('tabard') and c is J['thigh_'+s_]: continue
                t=a*ws(k_);P=rot(P,c,t);an+=t
        f=np.array(q['i'],int).reshape(-1,3);off[m_]=k;X.append(P);AN.append(an);FX.append(np.full(len(v),m_ in skip)|(ws(['head'])>.5));AW.append(ws(ends('l',ARM)+ends('r',ARM)+ends('l',LOW)+ends('r',LOW)));FF.append(f+k);OW.append(np.full(len(f),z));k+=len(v)
    P=np.concatenate(X);an=np.concatenate(AN);fx=np.concatenate(FX);aw9=np.concatenate(AW);F9=np.concatenate(FF);ow=np.concatenate(OW);V9=np.concatenate([np.array(o[m_]['v'],float).reshape(-1,3) for m_ in nm]);DV=np.zeros((len(P),3));n_sn=n_pt=0;PT={}
    for view in 'fbr':
        Lv=[q for q in L if {'앞':'f','뒤':'b','옆':'r'}[q['방향']]==view]
        if not Lv: continue
        q=proj(P,view);sel=np.ones(len(F9),bool) if view!='r' else P[F9][:,:,0].mean(1)<=0;fi=np.where(sel)[0];fi=fi[np.argsort(q[F9[fi]][:,:,2].mean(1))];id_=np.zeros((H,WW,3),np.uint8);t=(q[F9][:,:,:2]*16).round().astype(np.int32)
        for i in fi: n=int(i)+1;cv2.fillConvexPoly(id_,t[i],(n&255,(n>>8)&255,n>>16),shift=4)
        id_=id_.astype(np.int64);id_=id_[...,0]+(id_[...,1]<<8)+(id_[...,2]<<16)-1;p1,g1=RIMF(cv2.morphologyEx((id_>=0).astype(np.uint8),cv2.MORPH_CLOSE,np.ones((3,3)))>0);ms_=cv2.GaussianBlur(masks[view].astype(np.float32),(0,0),1.6)>.5;p2,g2=RIMF(ms_);tr2=cKDTree(np.c_[p2,g2*14.])
        for e in Lv:
            x,y=e['자리'];w,h=e['칸'];pd=5;x0_,x1_,y0_,y1_=x-w/2-pd,x+w/2+pd,y-h/2-pd,y+h/2+pd
            if e['문제'].startswith('튀는'):
                r=id_[max(int(y-h/2),0):int(y+h/2)+1,max(int(x-w/2),0):int(x+w/2)+1];u,c_=np.unique(r[r>=0],return_counts=True);u=u[[nm[ow[i]] not in skip for i in u]] if len(u) else u
                if view=='r' and len(u): u=u[((not C_.get('arm_side'))&(aw9[F9[u]].mean(1)>.5)&(P[F9[u]][:,:,1].mean(1)<J['upperarm_l'][1]-.05))|(P[F9[u]][:,:,1].mean(1)<J['pelvis'][1]-.10)]   # 옆 그림에서는 팔이 몸통을 가린다: 몸통에 소매 그림을 칠하지 않는다
                for i in u: PT.setdefault((nm[ow[i]],view),set()).add(int(i))
                continue
            k_=(p1[:,0]>x0_)&(p1[:,0]<x1_)&(p1[:,1]>y0_)&(p1[:,1]<y1_)
            if k_.sum()<4: continue
            a_,ga=p1[k_],g1[k_];_,j=tr2.query(np.c_[a_,ga*14.]);d=p2[j]-a_;ok=(np.hypot(*d.T)<C_.get('touch_max',.035)*(y1-y0))&((ga*g2[j]).sum(1)>.5)
            if ok.sum()<4: continue
            a_,d=a_[ok],((d*ga).sum(1)[:,None]*ga)[ok];cd=np.where((q[:,0]>x0_-8)&(q[:,0]<x1_+8)&(q[:,1]>y0_-8)&(q[:,1]<y1_+8)&~fx)[0]
            if view=='r': cd=cd[P[cd,0]<=.02]
            if not len(cd): continue
            dd,jj=cKDTree(a_).query(q[cd,:2],k=min(6,len(a_)));dd,jj=(dd[:,None],jj[:,None]) if dd.ndim==1 else (dd,jj);ww=np.exp(-(dd/5.)**2)+1e-9;mv=(d[jj]*ww[...,None]).sum(1)/ww.sum(1)[:,None];fo=np.exp(-(dd[:,0]/C_.get('touch_soft',9.))**2)[:,None];mv=mv*fo;u_=np.zeros((len(cd),3));u_[:,1]=-mv[:,1]/SC;u_[:,2 if view=='r' else 0]=mv[:,0]/FR/SC*(-1 if view=='b' else 1);big=np.linalg.norm(u_,axis=1)>np.linalg.norm(DV[cd],axis=1);DV[cd[big]]=u_[big];n_sn+=1
    ca,sa=np.cos(-an),np.sin(-an);V9=V9+np.stack([ca*DV[:,0]-sa*DV[:,1],sa*DV[:,0]+ca*DV[:,1],DV[:,2]],1)
    for m_ in nm: n=len(o[m_]['v'])//3;o[m_]['v']=V9[off[m_]:off[m_]+n].round(5).ravel().tolist()
    dst=o.setdefault('cloth@',dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[])) if PT else None;gone={}
    for (m_,view),S in PT.items():   # 튀는 면: 그 방향의 원화를 입힌 새 조각으로 옮긴다
        q=o[m_];nv=len(q['v'])//3;f=np.array(sorted(S));f=np.concatenate([np.full(0,0),f]).astype(int);g=F9[f]-off[m_];us=np.unique(g);mp=-np.ones(nv,int);mp[us]=np.arange(len(us));xy=proj(P[us+off[m_]],view)[:,:2];r_,c_=xy[:,1].round().astype(int).clip(0,H-1),xy[:,0].round().astype(int).clip(0,WW-1);er=cv2.erode(masks[view].astype(np.uint8),np.ones((5,5)))>0;ii=edt(~er,return_distances=False,return_indices=True);o_=~er[r_,c_];xy[o_]=np.stack([ii[1][r_,c_],ii[0][r_,c_]],1)[o_];uv=(xy/[WW,H]).round(5);k0=len(dst['v'])//3;nw=len(q['b'])//nv
        for ky,x in(('v',np.array(q['v'],float).reshape(-1,3)[us]),('n',np.array(q['n'],float).reshape(-1,3)[us]),('u',uv),('u2',uv),('c',np.stack([np.full(len(us),0. if view=='r' else 1.),np.ones(len(us)),np.ones(len(us))],1)),('b',np.array(q['b'],object).reshape(nv,-1)[us]),('w',np.array(q['w'],float).reshape(nv,-1)[us])): dst[ky]=list(dst[ky])+np.asarray(x).ravel().tolist()
        dst['i']=list(dst['i'])+(mp[g]+k0).ravel().tolist();gone.setdefault(m_,set()).update((f-np.where(ow==nm.index(m_))[0][0]).tolist());n_pt+=len(f)
    for m_,S in gone.items():
        f=np.array(o[m_]['i'],int).reshape(-1,3);n0=len(FF[nm.index(m_)]);kp=np.ones(len(f),bool);kp[[i for i in S if i<n0]]=False;o[m_]['i']=f[kp].ravel().tolist()
    print('콕 집어 고침: 가장자리 %d곳, 다시 칠한 면 %d'%(n_sn,n_pt))
def extras():   # 테두리 재질·빈 자리 색·땋은 머리·화살통 (변수 이름이 아래 채점과 섞이지 않게 함수로)
    RIM=C_.get('rim_mat',{})   # 깃·팔 보호대 테두리가 금이 아닌 원화: {'collar':'trim','vambrace':'leather2'}
    for kd,mt in RIM.items():
        for kind,i,al in GROUP:
            if kind!=kd or 'gold' not in o: continue
            q=o['gold'];gi=np.array([a for a in al if M[a]=='gold']);tr9=cKDTree(V[gi]);v=np.array(q['v'],float).reshape(-1,3);f=np.array(q['i'],int).reshape(-1,3);hit=(tr9.query(v)[0]<2e-4)[f].all(1)
            if not hit.any(): continue
            u9=np.unique(f[hit]);mp=-np.ones(len(v),int);mp[u9]=np.arange(len(u9));t_=o.setdefault(mt,dict(v=[],n=[],u=[],u2=[],c=[],i=[],b=[],w=[]));k0=len(t_['v'])//3
            for ky,d9 in (('v',3),('n',3),('u',2),('u2',2),('c',3),('b',4),('w',4)): t_[ky]+=np.array(q[ky],dtype=object).reshape(-1,d9)[u9].ravel().tolist()
            t_['i']+=(mp[f[hit]]+k0).ravel().tolist();q['i']=f[~hit].ravel().tolist();print('테두리 재질 바꿈:',kd,'→',mt,int(hit.sum()),'면')
    if C_.get('fill_art',True):   # 원화가 안 닿은 자리는 단색 얼룩 대신, 같은 재질에서 가장 가까운 원화 자리의 색을 이어 쓴다
        for m in [k for k in o if k.endswith('@') and k[:-1] in ('tabard','cloth','cuirass')]:
            q=o[m];v=np.array(q['v'],float).reshape(-1,3);c=np.array(q['c'],float).reshape(-1,3);us=np.zeros(len(v),bool);us[np.array(q['i'],int)]=True;good=(c[:,2]>.85)&us;bad=(c[:,2]<.75)&us&((v[:,1]>J['pelvis'][1]+.02)|(m!='cloth@'))
            if good.sum()<50 or not bad.any(): continue
            g=np.where(good)[0];d9,j9=cKDTree(v[g]).query(v[bad]);far=d9>C_.get('fill_reach',.07);b=np.where(bad)[0][~far];s9=g[j9[~far]];u=np.array(q['u'],float).reshape(-1,2);u2=np.array(q['u2'],float).reshape(-1,2);u[b]=u[s9];u2[b]=u2[s9];c[b,0]=c[s9,0];c[b,2]=1.;q['u']=u.round(5).ravel().tolist();q['u2']=u2.round(5).ravel().tolist();q['c']=c.round(3).ravel().tolist();print('빈 자리에 원화 색 잇기:',m,len(b),'점')
    if os.path.exists(OUT+'braid_raw.json') and 'braid' in RC['parts']:
        Q9=json.load(open(OUT+'braid_raw.json'))['braid'];bp=info['rc']['braid_px'];hv=np.array(o['hair']['v'],float).reshape(-1,3);hv=hv[np.unique(np.array(o['hair']['i'],int))];s9=np.ptp(np.percentile(hv[:,0],[.5,99.5]))/bp['width'];p=np.array(Q9['v'],float).reshape(-1,3);p=np.stack([p[:,0],-p[:,2],p[:,1]],1) if False else np.stack([p[:,0],p[:,1],p[:,2]],1)
        raw=np.stack([p[:,0],-p[:,2],p[:,1]],1)   # add 가 (x,y,z)→(x,z,-y) 로 바꾼 것을 되돌린다 → (가로, 그림 세로, 옆 그림 가로)
        zf=np.percentile(hv[:,2],99.5);yt=hv[:,1].max();v=np.stack([-raw[:,0]*s9,yt-(raw[:,1]-bp['top'])*s9,zf-(bp['front']-raw[:,2])*s9],1);bk=hv[:,2].min();mid=(v[:,1]>yt-.55*(yt-hv[:,1].min()));off=C_.get('braid_out',.012)+bk-np.percentile(v[mid][:,2],25) if mid.any() else 0;
        if C_.get('braid_seat',True):   # 땋은 머리는 원화 자리에 두고, 그 자리까지 부푼 머리통 뒷면을 눌러 반쯤 묻히게 한다(리본·묶음이 뒤로 밀려나지 않게)
            hh_=np.array(o['hair']['v'],float).reshape(-1,3);yb_9=np.linspace(v[:,1].min(),v[:,1].max(),40);zm_=np.array([(lambda q_:(np.percentile(q_[:,2],8)+np.percentile(q_[:,2],92))/2 if len(q_)>6 else np.nan)(v[np.abs(v[:,1]-y_)<.018]) for y_ in yb_9]);wm_=np.array([(lambda q_:np.percentile(np.abs(q_[:,0]-np.median(q_[:,0])),92) if len(q_)>6 else np.nan)(v[np.abs(v[:,1]-y_)<.018]) for y_ in yb_9]);gd_=~np.isnan(zm_)
            if gd_.sum()>8:
                zt_=gaussian_filter1d(np.interp(hh_[:,1],yb_9[gd_],gaussian_filter1d(zm_[gd_],1.5,mode='nearest')),.01) if 0 else np.interp(hh_[:,1],yb_9[gd_],gaussian_filter1d(zm_[gd_],1.5,mode='nearest'));wt_9=np.interp(hh_[:,1],yb_9[gd_],wm_[gd_]);ax_=np.abs(hh_[:,0]-np.median(v[:,0]));fx_=np.clip(1-(ax_-wt_9)/.055,0,1);fx_=fx_*fx_*(3-2*fx_);dz_=np.clip(zt_+.004-hh_[:,2],0,.14)*fx_*(hh_[:,1]>v[:,1].min()-.01);hh_[:,2]+=dz_;o['hair']['v']=hh_.round(5).ravel().tolist();print('땋은 머리 앉히기: 머리 뒷면 최대 %.0fmm 누름, 예전 밀림 %.0fmm'%(dz_.max()*1000,off*1000));off=0
        v[:,2]+=np.clip(off,-.06,.06);n=np.array(Q9['n'],float).reshape(-1,3)*[-1,1,-1];f=np.array(Q9['i'],int).reshape(-1,3);g9=(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])*n[f].mean(1)).sum();f=f if g9<0 else f[:,::-1]
        t=np.clip((yt-.45*(yt-hv[:,1].min())-v[:,1])/.45,0,1);nv=len(v);Q9.update(v=v.round(5).ravel().tolist(),n=n.round(4).ravel().tolist(),i=f.ravel().tolist(),b=np.array([['head','neck_01','spine_03','spine_03']]*nv).ravel().tolist(),w=np.stack([1-t*.75,t*.35,t*.40,0*t],1).round(4).ravel().tolist());o['braid']=Q9;print('땋은 머리: 길이 %.0fmm'%(np.ptp(v[:,1])*1000))
    if os.path.exists(OUT+'quiver_raw.json') and 'quiver' in RC['parts']:   # 화살통: 치마 겉면에 붙여 허리 오른쪽 뒤에 기울여 단다
        Q9=json.load(open(OUT+'quiver_raw.json'));pv=np.asarray(J['pelvis'],float);ts=np.concatenate([np.array(o[k]['v'],float).reshape(-1,3)[np.unique(np.array(o[k]['i'],int))] for k in ('tabard@','cuirass@','cloth@') if k in o and len(o[k]['i'])]);zc=ts[np.abs(ts[:,1]-pv[1])<.05][:,2].mean();an_=np.radians(C_.get('quiver_angle',128));dr=np.array([-np.sin(an_),0,np.cos(an_)]);rel=ts-[pv[0],0,zc];hz=np.hypot(rel[:,0],rel[:,2]);k_=(np.abs(ts[:,1]-pv[1]-.02)<.10)&((rel@dr)/np.maximum(hz,1e-6)>.93)&(hz<.30);rr_=np.percentile(hz[k_],92) if k_.sum()>4 else .17
        ty,tx=dr*-1,np.array([0,1.,0]);side=np.cross(tx,dr);tl=np.radians(C_.get('quiver_tilt',14));up9=np.array([0,np.cos(tl),0])-side*np.sin(tl)*np.sign(side[2] or 1)*1.;sd9=np.cross(up9,dr);R9=np.stack([sd9/np.linalg.norm(sd9),up9,dr],1);at9=np.array([pv[0],pv[1]-.055,zc])+dr*(rr_+.030)
        for k_,q in Q9.items():
            v=np.array(q['v'],float).reshape(-1,3)@R9.T+at9;q['v']=v.round(5).ravel().tolist();q['n']=(np.array(q['n'],float).reshape(-1,3)@R9.T).round(4).ravel().tolist();n9=len(v);q['b']=['pelvis']*(4*n9);q['w']=[1,0,0,0]*n9;o[k_]=q
        print('화살통: 골반에서 %.0fmm 바깥'%((rr_+.03)*1000))
if os.environ.get('TOUCH_SRV'):   # 시험 모드: 몸은 한 번만 만들어 두고, 고칠 자리 목록이 들어올 때마다 갈라져 나와 마무리만 한다
    print('READY',flush=True)
    for ln_ in sys.stdin:
        sys.stdout.flush();pid_=os.fork()
        if pid_==0: q_=json.loads(ln_);RC['touch']=q_.get('touch') or [];C_.update(q_.get('cast') or {});break   # 고칠 자리와 마무리 방식(새로 세우기·머리 맞춤 등)을 함께 받는다
        print('DONE',os.waitpid(pid_,0)[1],flush=True)
    else: sys.exit(0)
extras()
import hashlib as _hl,shutil as _sh   # 얼굴 그림 보정은 늘 처음 그림에서 한 번만: 다시 만들 때마다 겹쳐 칙칙해지는 것 방지
_fp,_f0,_fh=OUT+'face.png',OUT+'face0.png',OUT+'face_done.txt';_md=lambda q:_hl.md5(open(q,'rb').read()).hexdigest()
if os.path.exists(_fp):
    if os.path.exists(_fh) and os.path.exists(_f0) and open(_fh).read()==_md(_fp): _sh.copyfile(_f0,_fp)
    else: _sh.copyfile(_fp,_f0)
if C_.get('head_match'): headmatch()
if C_.get('ribbon_fit',True): ribbonfit()
if 'face' in o and 'eye' in o and C_.get('neck_loft',RC.get('sex')=='f'): neckfix()
if 'face' in o and 'eye' in o: chinsoft();cheekclean()
if os.path.exists(_fp): open(_fh,'w').write(_md(_fp))
if not LITE and C_.get('tuck',True): tuck()
if not LITE and C_.get('hip_loft',True): hiploft()
if not LITE and C_.get('arm_loft',True): armloft()
if not LITE and C_.get('chest_loft',False): chestloft()   # 팔 통 다음: 가슴 옆면이 팔 속까지 이어져 틈이 없다
if not LITE and C_.get('leg_loft','greave' in RC['parts']): legloft()
TCH_=RC.get('touch') or []
for L9_ in ([] if LITE else TCH_): touch(L9_)   # 한 차례 고친 뒤 다시 검사해서 나온 자리를 이어서 고친다
for m9_ in [k for k in o if len(o[k]['i'])<3 or len(o[k]['v'])<9]: o.pop(m9_)
json.dump(o,open(OUT+'armor.json','w'))
info['cast']={}
for m in SL:
    if m in KEEP: continue
    i=np.arange(n_)[SL[m]];i=i[tot[i]>.6]
    if len(i)>20: pxl=smp(art.astype(float),A[i,0]*WW,A[i,1]*H);info['cast'][m]=np.median(pxl,0).round().astype(int).tolist()
if 'blue' in info['cast'] and 'cloth' in info['cast'] and np.abs(np.array(info['cast']['blue'])-np.array(info['cast']['cloth'])).max()<45: info['cast']['cloth']=info['cast']['blue']   # 그림이 없는 자리의 바탕색도 옷감색으로
if 'blue' in info['cast']: info['pal']['cloth']=[int(min(255,c_*k9)) for c_,k9 in zip(info['cast']['blue'],(1.45,1.45,1.85))]
sk9=np.isin(M,('cloth','tabard','blue'))&(lab!=1)&(lab!=2)&~CLEAN;yb9=J['pelvis'][1]-.62;pr9=[]
for k_ in range(18):   # 치마 굵기표: 늘어뜨린 손이 치마 속으로 들어가지 않게 동작 가공이 쓴다
    q9=V[sk9&(np.abs(V[:,1]-(yb9+k_*.05))<.03)];pr9.append([round(float(np.percentile(np.abs(q9[:,0]),98)),4),round(float(np.percentile(q9[:,2],1)),4),round(float(np.percentile(q9[:,2],99)),4)] if len(q9)>8 else [0.,0.,0.])
info['skirt']=dict(y0=round(float(yb9),4),dy=.05,w=pr9)
json.dump(okj(info),open(OUT+'info.json','w'),ensure_ascii=False)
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
    J2=FT.joints(Jb,f_);yl=np.array([x for q in o.values() for x in q['v'][1::3]]);info['rc'].setdefault('fit',{})['scale']=round(float(RC.get('height',1.84)*hgt/(yl.max()-yl.min())),3)
    if C_.get('eye_height',True) and 'face' in o:   # 키는 눈높이로 맞춘다: 묶은 머리·투구 장식이 높다고 몸이 작아지지 않게
        ye=np.array(o['eye']['v'],float).reshape(-1,3)[:,1].mean()-yl.min() if 'eye' in o else None
        if ye: sc8=RC.get('height',1.84)*hgt*(.922 if RC.get('sex')!='f' else .905)/ye;info['rc']['fit']['scale']=round(float(np.clip(sc8,info['rc']['fit']['scale']*.97,info['rc']['fit']['scale']*1.10)),3);print('키 맞춤: 눈높이 기준 배율 %.3f'%info['rc']['fit']['scale'])
    json.dump(o,open(OUT+'armor.json','w'));json.dump({k:[float(v[0]),float(v[2]),-float(v[1])] for k,v in J2.items()},open(OUT+'joints.json','w'));json.dump(okj(info),open(OUT+'info.json','w'),ensure_ascii=False);print('체형:',BT)
if os.environ.get('TOUCH_SRV'): sys.stdout.flush();os._exit(0)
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

# 삼막전쟁 사람 캐릭터 제작기: python3 make.py recipes/<이름>.json [--lite]
import numpy as np,pickle,json,sys,os
RC=json.load(open(sys.argv[1]));LITE='--lite' in sys.argv;ON=lambda p:p in RC['parts'];PARAM=lambda p,k,d:(RC['parts'].get(p) or {}).get(k,d)
OUT='sl/taw/%s%s/'%(RC['id'],'_lite' if LITE else '');os.makedirs(OUT,exist_ok=True);sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import palette;PAL=palette.run(RC,OUT);PAL['trim']=RC.get('palette',{}).get('trim',[214,198,172])
from PIL import Image,ImageDraw,ImageFilter
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d
B=pickle.load(open('body.pkl','rb')); J=B['J']
if RC.get('sex')=='f':   # 여자 몸: 눈높이가 같아지게 키워서 몸·손·다리만 바꾸고, 얼굴은 원화가 만드므로 같은 머리를 쓴다
    BF=pickle.load(open('body_f.pkl','rb'));sf_=B['eyes'][0][:,2].mean()/BF['eyes'][0][:,2].mean();hd_=lambda V,F,up:F[((V[:,2]>1.46)[F].all(1)) if up else ((V[:,2]<1.46)[F].all(1))]
    for n_ in ('jerkin','gambeson','hose','boots_tall'): c_,f_,w_=BF[n_];B[n_]=(c_*sf_,f_,w_);B['D'][n_]={k:d*sf_ for k,d in BF['D'][n_].items()}
    Vm,Fm,Wm=B['body'];Vf,Ff,Wf=BF['body'];Vf=Vf*sf_;B['body']=(np.concatenate([Vm,Vf]),np.concatenate([hd_(Vm,Fm,True),hd_(Vf,Ff,False)+len(Vm)]),list(Wm)+list(Wf));Dm,Df=B['D']['body'],BF['D']['body'];B['D']['body']={k:np.concatenate([Dm.get(k,np.zeros_like(Vm)),Df.get(k,np.zeros_like(Vf))*sf_]) for k in set(Dm)|set(Df)}
    hj_={k for k in J if k.startswith(('head','neck','eye','jaw'))};J={k:(J[k] if k in hj_ else np.asarray(BF['J'][k])*sf_) for k in J};B['J']=J
BD={'strong':1.,'heavy':.35,**(RC.get('body') or {})}
for n_,D_ in B.pop('D').items():
    c_,f_,w_=B[n_];B[n_]=(c_+sum(D_[k]*v for k,v in BD.items() if k in D_),f_,w_)
FR=RC.get('frame',1.12);KX=np.array([1/FR,1/FR,1.])
P={}   # 재질 -> 조각들
def nz(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def vnorm(V,F):
    n=np.zeros_like(V); f=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
    for i in range(3): np.add.at(n,F[:,i],f)
    return nz(n)
def add(mat,V,F,W,uv=None,N=None,name='',uv2=None,col=None):
    V=np.asarray(V,float);F=np.asarray(F,int)
    if uv is None: uv=np.stack([V[:,0]*4+V[:,1]*2,V[:,2]*4],1)
    if isinstance(W,dict): W=[W]*len(V)
    if mat=='inner': return      # 안쪽은 셰이더가 어둡게 그린다(면 절약)
    P.setdefault(mat,[]).append((V,F,vnorm(V,F) if N is None else N,np.asarray(uv,float),W,uv if uv2 is None else uv2,np.ones((len(V),3)) if col is None else col))
def band(path,Nr,inn,W,w=.022,h=.010,closed=False,mat='gold'):
    path=np.asarray(path,float)
    if LITE and len(path)>12:
        q=pick(len(path),14 if closed else 11,closed);path=path[q];Nr=np.asarray(Nr)[q];inn=np.asarray(inn)[q] if np.ndim(inn)>1 else inn;W=W if isinstance(W,dict) else [W[i] for i in q]
    n=len(path);T=nz(np.roll(path,-1,0)-np.roll(path,1,0)) if closed else nz(np.gradient(path,axis=0))
    Nr=nz(Nr-T*(Nr*T).sum(1)[:,None]);Bn=np.cross(T,Nr);Bn*=np.sign((Bn*inn).sum(1).mean() or 1)
    sec=np.array([(-.16,-.35),(-.02,1.0),(.92,1.0),(1.0,-.25)] if LITE else [(-.16,-.35),(-.13,.62),(.10,1.0),(.80,1.0),(1.0,.45),(1.0,-.25)]);a=n+1 if closed else n
    for k in range(len(sec)-1):
        q=sec[k:k+2];G=path[:,None]+Bn[:,None]*q[None,:,:1]*w+Nr[:,None]*q[None,:,1:]*h
        V=G.reshape(-1,3);F=grid(a,2)%(2*n);m=vnorm(V,F);d=sec[k+1]-sec[k];on=np.array([-d[1]*w,d[0]*h]) if False else np.array([-(d[1])*h,d[0]*w]);ref=nz(Bn*on[0]+Nr*on[1]).repeat(2,0)
        if (m*ref).sum()<0:F=F[:,::-1];m=-m
        add(mat,V,F,[W]*(2*n) if isinstance(W,dict) else [W[i] for i in range(n) for _ in range(2)],np.stack([np.repeat(np.arange(n)*.12,2),np.tile([0,.3],n)],1),nz(m*.55+ref*.45),col=np.full((2*n,3),([.8,1.02,.7] if LITE else [.70,.92,1.04,1.0,.62])[k]))
def simp(V,F,W,n):
    import fast_simplification as fs
    _,ix,inv=np.unique(np.round(V,4),axis=0,return_index=True,return_inverse=True);inv=inv.ravel();F=inv[F];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])];V=V[ix];W=[W[i] for i in ix]
    if not LITE or len(F)<=n: return V,F,W
    v,f=fs.simplify(V.astype(np.float32),F.astype(np.int32),target_count=n);i=cKDTree(V).query(v)[1];return v.astype(float),np.asarray(f),[W[k] for k in i]
pick=lambda n,k,c=False:np.unique(np.round(np.linspace(0,n if c else n-1,k+(1 if c else 0))).astype(int))[:(k if c else None)]
def grid(a,b,closed=False):   # a줄 b칸
    F=[]
    for i in range(a-1):
        for j in range(b if closed else b-1):
            p,q=i*b+j,i*b+(j+1)%b; r,s=p+b,q+b; F+=[[p,q,s],[p,s,r]]
    return np.array(F)
CHAIN={}
def chain(nm,root,pts,end):
    CHAIN[nm]={'root':root,'pts':[[p[0],p[2],-p[1]] for p in pts],'end':[end[0],end[2],-end[1]]};zs=[p[2] for p in pts]+[end[2]];bn=[root]+['%s_%d'%(nm,i+1) for i in range(len(pts))]
    def w(z):
        k=float(np.interp(-z,-np.array(zs),np.arange(len(zs))));
        if k<.35: return mixw({bn[0]:1.},{bn[1]:1.},k/.35)
        for q in range(1,len(pts)):
            if k<q-.3: return {bn[q]:1.}
            if k<q+.3: return mixw({bn[q]:1.},{bn[q+1]:1.},(k-q+.3)/.6)
        return {bn[-1]:1.}
    return w
def mixw(a,b,t):
    d={}
    for k,v in a.items(): d[k]=d.get(k,0)+v*(1-t)
    for k,v in b.items(): d[k]=d.get(k,0)+v*t
    return d
def tube(path,W,r=.008,mat='gold',closed=False,k=8,flat=1.0,up=None):
    path=np.asarray(path,float)
    if LITE:
        k=min(k,5);q=pick(len(path),min(len(path),12),closed);path=path[q];W=W if isinstance(W,dict) else [W[i] for i in q]
    n=len(path)
    T=nz(np.roll(path,-1,0)-np.roll(path,1,0)) if closed else nz(np.gradient(path,axis=0))
    u=np.array([0,0,1.]) if up is None else np.asarray(up,float)
    A=nz(np.cross(T,np.broadcast_to(u,T.shape)+1e-4)); C=np.cross(A,T)
    th=np.linspace(0,2*np.pi,k,endpoint=False)
    V=(path[:,None]+r*(np.cos(th)[None,:,None]*A[:,None]+flat*np.sin(th)[None,:,None]*C[:,None])).reshape(-1,3)
    F=grid(n+1 if closed else n,k,True)%(n*k)
    N=nz((np.cos(th)[None,:,None]*A[:,None]+np.sin(th)[None,:,None]*C[:,None]).reshape(-1,3))
    fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
    if (fn*N[F[:,0]]).sum()<0: F=F[:,::-1]
    WW=[W]*len(V) if isinstance(W,dict) else [W[i] for i in range(n) for _ in range(k)]
    add(mat,V,F,WW,N=N)
def plate(G,Wr,mat,rim=.0075,thick=.006,closed=False,uv=None,rims=(1,1,1,1),rimmat='gold'):
    """G[a,b,3] 바깥면. 안쪽면을 덧대고 가장자리에 금테"""
    if LITE:
        a,b,_=G.shape;qi=pick(a,min(a,4 if a<14 else 6));qj=pick(b,min(b,14),True) if closed else pick(b,min(b,11));uv=None if uv is None else np.asarray(uv).reshape(a,b,2)[qi][:,qj].reshape(-1,2);G=G[qi][:,qj];W0=Wr;Wr=lambda i,j:W0(qi[i],qj[j])
    a,b,_=G.shape;V=G.reshape(-1,3);F=grid(a,b,closed);N=vnorm(V,F)
    c=V.mean(0)
    Wv=[Wr(i,j) for i in range(a) for j in range(b)]
    if plate.out is not None: 
        if ((V-plate.out)*N).sum()<0: F=F[:,::-1];N=-N
    ei=np.minimum(np.arange(a),a-1-np.arange(a))/(a-1);ej=np.full(b,1.) if closed else np.minimum(np.arange(b),b-1-np.arange(b))/(b-1)
    ao=np.clip(.52+np.minimum(ei[:,None]*3.2,ej[None,:]*3.6),0,1)*np.linspace(1.10,.84,a)[:,None]
    q_=np.stack(np.meshgrid(np.full(b,.5) if closed else np.linspace(0,1,b),np.linspace(0,1,a)),-1).reshape(-1,2)
    add(mat,V,F,Wv,uv,N,uv2=q_,col=np.repeat(ao.reshape(-1,1),3,1)); add('inner',V-N*thick,F[:,::-1],Wv,uv,-N)
    idx=lambda i,j:Wv[i*b+j]
    Ng=N.reshape(a,b,3)
    def rb(pa,nn,ii,ix): band(pa,nn,ii,ix,rim*2.7,max(.008,rim*1.05),closed and len(pa)==b,rimmat)
    if rims[0]: rb(G[0],Ng[0],G[1]-G[0],[idx(0,j) for j in range(b)])
    if mat=='steel' and rim>.0095 and rims[1] and 'rivets' in globals(): rivets(G[-1]+Ng[-1]*(rim*1.02)+nz(G[-2]-G[-1])*rim*1.25,Ng[-1],[idx(a-1,j) for j in range(b)])
    if rims[1]: rb(G[-1],Ng[-1],G[-2]-G[-1],[idx(a-1,j) for j in range(b)])
    if not closed:
        if rims[2]: rb(G[:,0],Ng[:,0],G[:,1]-G[:,0],[idx(i,0) for i in range(a)])
        if rims[3]: rb(G[:,-1],Ng[:,-1],G[:,-2]-G[:,-1],[idx(i,b-1) for i in range(a)])
plate.out=None
def rivets(path,Nr,W,step=.055,r_=.0062,mat='gold'):   # 금테를 따라 못 머리
    if LITE: return
    path=np.asarray(path);d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))];n=max(2,int(d[-1]/step));
    for t in np.linspace(0,d[-1],n+2)[1:-1]:
        i=int(np.argmin(abs(d-t)));dome(np.array([np.interp(t,d,path[:,k]) for k in range(3)]),nz(Nr[i]),[(r_,-.002),(r_*.9,r_*.45),(r_*.5,r_*.85),(.0003,r_)],W if isinstance(W,dict) else W[i],mat,8)
def dome(c,nn,pr,W,mat='gold',k=20):
    if LITE:k=8;pr=[pr[i] for i in pick(len(pr),4)]
    e1=nz(np.cross(nn,[0,0,1.]));e2=np.cross(nn,e1);t=np.linspace(0,2*np.pi,k,endpoint=False);G=np.array([[c+nn*h+r_*(np.cos(a)*e1+np.sin(a)*e2) for a in t] for r_,h in pr])
    for i in range(len(pr)-1):
        v=G[i:i+2].reshape(-1,3);f=grid(2,k,True);n=vnorm(v,f)
        if (np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])@nn).sum()<-1e-9 or (pr[i][0]==pr[i+1][0] and (n*(v-c)).sum()<0):f=f[:,::-1];n=-n
        add(mat,v,f,W,np.zeros((2*k,2)),n,col=np.full((2*k,3),[.7,.95,.75,1.05,1.1,1.12][min(i,5)]))
def frame(p,q,ref):
    d=nz(q-p); x=nz(ref-d*np.dot(ref,d)); return d,x,np.cross(d,x)
def measure(names,p,q,ref,smax,S,nth=48,win=.02,rmax=.16,only=None):
    """축 p→q 둘레로 몸 표면까지의 거리 r[s,θ]"""
    d,x,y=frame(p,q,ref); pts=[]
    for n in names:
        V,F,W=B[n]
        m=np.array([only is None or sum(w.get(k,0) for k in only)>.35 for w in W])
        V2=V[m]; pts.append(V2)
        # 면 가운데도
        fm=m[F].all(1); pts.append(V[F[fm]].mean(1))
    X=np.concatenate(pts)-p; s=X@d; a=X@x; b=X@y; r=np.hypot(a,b); t=np.arctan2(b,a)
    R=np.zeros((len(S),nth)); ths=np.linspace(-np.pi,np.pi,nth,endpoint=False)
    for i,si in enumerate(S):
        m=(abs(s-si)<win)&(r<rmax)
        for j,tj in enumerate(ths):
            dt=abs((t[m]-tj+np.pi)%(2*np.pi)-np.pi); q2=r[m][dt<.22]
            R[i,j]=q2.max() if len(q2) else np.nan
    for i in range(len(S)):
        v=R[i]; ok=~np.isnan(v); 
        if ok.any(): R[i]=np.interp(ths,ths[ok],v[ok],period=2*np.pi)
    R=np.where(np.isnan(R),np.nanmean(R),R)
    R=gaussian_filter1d(gaussian_filter1d(R,2.0,axis=1,mode='wrap'),1.2,axis=0,mode='nearest')
    return ths,R,(d,x,y)
def rev(p,fr,S,ths,R):
    d,x,y=fr
    return p+np.asarray(S)[:,None,None]*d+R[...,None]*(np.cos(ths)[None,:,None]*x+np.sin(ths)[None,:,None]*y)
def at(ths0,R,th): return np.stack([np.interp(th,ths0,r,period=2*np.pi) for r in R])
UVsc=lambda a,b,u=1,v=1: np.stack(np.meshgrid(np.linspace(0,u,b),np.linspace(0,v,a)),-1).reshape(-1,2)

# ===== 가슴판: 원본 조끼를 부풀려 만든다 =====
V,F,W=B['jerkin']
key=np.round(V,4); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel()
V=V[ix];W=[W[i] for i in ix];F=inv[F];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
m=(V[:,2]>1.005)[F].all(1); F=F[m]
# 같은 자리 안팎 두 겹이면 바깥만
from collections import defaultdict
nb=defaultdict(set)
for a,b,c in F: nb[a]|={b,c};nb[b]|={a,c};nb[c]|={a,b}
ed=defaultdict(int)
for t in F:
    for k in range(3): ed[tuple(sorted((t[k],t[(k+1)%3])))]+=1
be=[e for e,c in ed.items() if c==1]; bset={i for e in be for i in e}
bn=defaultdict(list)
for a,b in be: bn[a].append(b);bn[b].append(a)
for it in range(8):
    V2=V.copy()
    for i,s in nb.items():
        s=bn[i] if i in bset else list(s)
        V2[i]=V[i]*.5+V[list(s)].mean(0)*.5
    V=V2
c=np.array([0,-.03,0]); N=vnorm(V,F); rad=nz((V-[0,-.02,0])*[1,1,0])
if (N*rad).sum()<0: F=F[:,::-1];N=-N
z=V[:,2]; chest=np.exp(-((z-1.33)/.085)**2); front=np.clip(-N[:,1],0,1)
V=V+N*.021+np.stack([0*z,-front*chest*.030,0*z],1)+np.stack([np.sign(V[:,0])*np.exp(-((z-1.36)/.09)**2)*.010*abs(N[:,0]),0*z,0*z],1)
V[:,0]*=1-.11*np.exp(-((V[:,2]-1.075)/.075)**2);V[:,1]=-.02+(V[:,1]+.02)*(1-.07*np.exp(-((V[:,2]-1.075)/.075)**2))
V[:,1]-=.012*PARAM('cuirass','ridge',1.)*np.exp(-(V[:,0]/.030)**2)*np.clip((V[:,2]-1.04)/.08,0,1)*np.clip((1.44-V[:,2])/.06,0,1)*(V[:,1]<-.06)
N=vnorm(V,F)
fr=N[:,1]<0.0
def cuv(V,isf): 
    u=np.clip((V[:,0]+.24)/.48,0,1); v=np.clip((1.56-V[:,2])/.58,0,1)
    return np.stack([np.where(isf,u*.5,1-u*.5),v],1)
ff=(N[F].mean(1)[:,1]<0)
for side in (True,False): add('cuirass',V,F[ff==side],W,cuv(V,np.full(len(V),side)),N)
add('inner',V-N*.008,F[:,::-1],W,None,-N)
seen=set()
for s in list(bn):
    if s in seen: continue
    loop=[s];seen.add(s);cur=s
    while True:
        nx=[q for q in bn[cur] if q not in seen]
        if not nx: break
        cur=nx[0];seen.add(cur);loop.append(cur)
    if len(loop)>12:
        L=V[loop]; L=gaussian_filter1d(L,1.5,axis=0,mode='wrap'); 
        if L.mean(0)[2]>1.05: band(gaussian_filter1d(L,2.5,axis=0,mode='wrap')+gaussian_filter1d(N[loop],3,axis=0,mode='wrap')*.007,gaussian_filter1d(N[loop],3,axis=0,mode='wrap'),np.array([V[list(nb[i])].mean(0)-V[i] for i in loop]),[W[i] for i in loop],.024,.012,True)
CV,CF,CW=V,F,W;CN=N; ctree=cKDTree(CV)
B['cuirass']=(CV,CF,CW)

V_,F_,W_=B['gambeson']
def weld(V,F,W):
    _,ix,inv=np.unique(np.round(V,4),axis=0,return_index=True,return_inverse=True);inv=inv.ravel();F=inv[F];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])];return V[ix],F,[W[i] for i in ix]
def orient(V,F,N,c): 
    return (F[:,::-1],-N) if ((V-c)*N).sum()<0 else (F,N)
V_,F_,W_=simp(V_,F_,W_,1300)
arm_=np.array([sum(v for k,v in w.items() if 'arm' in k or 'hand' in k or 'elbow' in k or 'wrist' in k) for w in W_]);cov=(arm_<.5)&(V_[:,2]>1.03)
F_=F_[~cov[F_].any(1)];n_=vnorm(V_,F_)
al=np.abs(V_[:,0]);fold=np.sin(al*150+V_[:,1]*60)*.0035+np.sin(al*83-V_[:,1]*90)*.003;V_=V_+n_*((.013*RC.get('sleeve',1.)+fold*(.4+.6*RC.get('sleeve',1.)))*np.clip((arm_-.3)*2,0,1)*np.clip((.47-al)/.05,0,1))[:,None]
n_=vnorm(V_,F_);add('cloth',V_,F_,W_,None,n_,col=np.repeat((.86+.16*n_[:,2:3]+fold[:,None]*22),3,1))
TALL=PARAM('boots','top',.46) if ON('boots') else 0
V_,F_,W_=simp(*B['hose'],1100 if not TALL else 1700);F_=F_[(V_[:,2]>(.455 if not TALL else TALL-.09))[F_].all(1)];n_=vnorm(V_,F_);z_=V_[:,2];puff=np.exp(-((z_-.66)/.12)**2)*.020;fold=np.sin(z_*95+V_[:,0]*40)*.0035*np.exp(-((z_-.60)/.10)**2);V_=V_+n_*(puff+fold)[:,None]
n_=vnorm(V_,F_);add('cloth',V_,F_,W_,None,n_,col=np.repeat((.84+.12*n_[:,2:3]+fold[:,None]*22),3,1))
if TALL:   # 긴 부츠: 발목 위 통을 종아리까지 올리고 윗단을 살짝 벌린다
    c_=B['boots_tall'] if B['boots_tall'][0][:,2].max()>TALL-.02 else B['hose'];V_,F_,W_=simp(*c_,2600);F_=F_[((V_[:,2]>.095)&(V_[:,2]<TALL+.01))[F_].all(1)];n_=vnorm(V_,F_);z_=V_[:,2];V_=V_+n_*(.009+.007*np.clip((z_-TALL+.05)/.05,0,1)+.0025*np.sin(z_*70)*np.clip((.26-z_)/.08,0,1))[:,None];V_[:,2]=np.minimum(V_[:,2],TALL);add('boot',V_,F_,W_,None,vnorm(V_,F_),col=np.repeat((.86+.14*np.clip((z_-.10)/.25,0,1))[:,None],3,1))
V_,F_,W_=simp(*B['boots_tall'],1500);F_=F_[(V_[:,2]<.20)[F_].all(1)]
for sx_ in (1,-1):
    sg='l' if sx_>0 else 'r';fc=F_[(V_[F_][:,:,0]*sx_>0).all(1)];u=np.unique(fc);mp=-np.ones(len(V_),int);mp[u]=np.arange(len(u));v=V_[u];c=v[v[:,2]<.06].mean(0)*[1,1,0]
    lw=np.clip((.125-v[:,2:3])/.05,0,1);v=(v-c)*(np.array([1.05,1.0,1.0])*(1-lw)+np.array([1.44,1.22,1.16])*lw)+c;f=mp[fc]
    # 장화 본: 잰 발 크기로 앞코 둥근 통장화를 새로 뜬다 (구멍 없음)
    from scipy.interpolate import PchipInterpolator as PC_
    w0=[W_[q_] for q_ in u];raw_=V_[u];fw=J['ball_'+sg]-J['foot_'+sg];fw=nz(fw*[1,1,0]);sd=np.array([-fw[1],fw[0],0]);an_=J['foot_'+sg]*[1,1,0];lo=v[v[:,2]<.06];toe=((lo-an_)@fw).max()*.94;hel=-((lo-an_)@fw).min()*.96;wb=np.ptp(lo@sd)/2*.90;cs=((lo.max(0)+lo.min(0))/2-an_)@sd
    up_=raw_[(raw_[:,2]>.125)&(raw_[:,2]<.16)]-an_;SK=RC.get('boot_shaft',.80);af,ab,aw=(up_@fw).max()*SK,-(up_@fw).min()*SK,np.ptp(up_@sd)/2*SK;ac=((up_@sd).max()+(up_@sd).min())/2
    K_=np.array([[0,.012,wb*.97,hel,toe-.004],[.016,.022,wb,hel+.002,toe],[.036,.036,wb*.99,hel+.002,toe-.002],[.054,.052,wb*.93,hel,toe-.016],[.068,.064,wb*.84,hel-.003,toe-.040],[.078,.074,wb*.77,hel-.006,toe-.068],[.090,.086,max(wb*.70,aw),hel-.011,max(toe-.100,af+.014)],[.108,.106,aw*1.03,(hel+ab)/2-.006,af+.005],[.122,.122,aw*.97,ab-.002,af+.001],[.128,.128,aw*.80,ab*.8,af*.8]])
    nr,nt=(56,40) if not LITE else (12,14);tk=np.r_[0,np.cumsum(np.hypot(np.diff(K_[:,0]),np.diff(K_[:,4]))+.004)];tk/=tk[-1];kk=PC_(tk,K_)(np.linspace(0,1,nr));tq=np.linspace(0,2*np.pi,nt,endpoint=False);co,si=np.cos(tq),np.sin(tq);pw=lambda x,e:np.sign(x)*np.abs(x)**e
    zf,zb,wd,bk,fr=[kk[:,q_][:,None] for q_ in range(5)];X_=np.where(co>0,fr*pw(co,.86)[None],bk*pw(co,.9)[None]);low=np.clip((.11-zf)/.05,0,1);rel=np.clip(X_/np.maximum(toe,1e-6),-1,1);shape=1+low*(.07*np.exp(-((rel-.55)/.28)**2)-.13*np.exp(-((rel-.10)/.22)**2)-.05*(rel<-.1));Y_=wd*pw(si,.82)[None]*shape+cs*low+ac*(1-low)
    Zz=zb+(zf-zb)*(co*.5+.5)[None];v=(an_+X_[...,None]*fw+Y_[...,None]*sd+Zz[...,None]*np.array([0,0,1.])).reshape(-1,3);f=grid(nr,nt,True);n=vnorm(v,f);f,n=orient(v,f,n,an_+[0,0,.06])
    # 겹가죽 두 겹과 발등 주름
    sh=np.ones(len(v));xl,zl=(v-an_)@fw,v[:,2]
    for px,pz,tl in ((.66,.060,.55),(.43,.082,.95)):
        d_=((xl-toe*px)+(zl-pz)*tl)/np.hypot(1,tl);up=zl>.034;v=v+n*(.0042*np.clip(.5-d_/.004,0,1)*np.exp(-np.maximum(-d_,0)/.030)*up)[:,None];sh*=1-.42*np.exp(-((d_-.0025)/.0035)**2)*up;sh*=1+.16*np.exp(-((d_+.0045)/.0035)**2)*up
    cr=np.sin((xl*.55+zl)*330)*np.exp(-((zl-.103)/.016)**2);sh*=1+.05*cr
    n=vnorm(v,f);f,n=orient(v,f,n,an_+[0,0,.06]);w=[w0[q_] for q_ in cKDTree(raw_*[1,1,1]).query(c+(v-c)/np.where(zl[:,None]<.1,[1.44,1.22,1.16],[1.05,1,1]))[1]];add('boot',v,f,w,None,n,col=np.repeat((np.clip(.70+zl*3.4,0,1.02)*sh*(.92+.12*n[:,2]))[:,None],3,1))
    def sl(p,nn):   # 면으로 자른 둘레
        d=(v-p)@nn;E=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);E=np.unique(np.sort(E,1),axis=0);m=d[E[:,0]]*d[E[:,1]]<0;E=E[m];t=(d[E[:,0]]/(d[E[:,0]]-d[E[:,1]]))[:,None];q=v[E[:,0]]*(1-t)+v[E[:,1]]*t;nq=nz(n[E[:,0]]*(1-t)+n[E[:,1]]*t);c_=q.mean(0);e1=nz(np.cross(nn,[0.31,.2,.9]));e2=np.cross(nn,e1);a_=np.arctan2((q-c_)@e2,(q-c_)@e1);rr=np.linalg.norm(q-c_,axis=1);B_=32;th_=np.linspace(-np.pi,np.pi,B_,endpoint=False);R_=np.array([max([r_ for r_,x in zip(rr,a_) if abs((x-t_+np.pi)%(2*np.pi)-np.pi)<.22] or [np.nan]) for t_ in th_]);ok=~np.isnan(R_)
        if ok.sum()<12: return None
        R_=gaussian_filter1d(np.interp(th_,th_[ok],R_[ok],period=2*np.pi),1,mode='wrap');o_=c_+R_[:,None]*(np.cos(th_)[:,None]*e1+np.sin(th_)[:,None]*e2);return o_,nz(o_-c_)
    KT_=cKDTree
    bt=KT_(v);nn=nz(np.array([0,0,1.])-fw*.18);L_=sl(an_+np.array([0,0,.108]),nn) if RC.get('boot_strap') else None
    if L_ is not None:
        q,nq=L_;q=q-nq*.002;band(q,nq,np.tile(nn,(len(q),1)),[w[q_] for q_ in bt.query(q)[1]],.017,.006,True,'leather2')
        if not LITE or True:
            q_=int(np.argmax(nq@nz(sd*sx_*(1 if (sd*[sx_,0,0]).sum()>0 else -1)+fw*.55)));dome(q[q_]+nq[q_]*.002+nn*.0085,nq[q_],[(.0155,.002),(.0155,.009),(.011,.0115),(.0100,.007),(.0003,.0065)],w[bt.query(q[q_])[1]],'gold',12 if not LITE else 6)
    from scipy.spatial import ConvexHull
    q=v[v[:,2]<.05][:,:2];hq=q[ConvexHull(q).vertices];hq=np.concatenate([hq,hq[:1]]);d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(hq,axis=0),axis=1))];hq=np.stack([np.interp(np.linspace(0,d[-1],30,endpoint=False),d,hq[:,i]) for i in (0,1)],1);hq=gaussian_filter1d(hq,1,axis=0,mode='wrap');o=hq.mean(0);tr=cKDTree(v)
    ring=[np.c_[o+(hq-o)*s_,np.full(30,zz)] for s_,zz in ((1.0,.040),(1.055,.036),(1.065,.0),(1.0,-.006))];tt_=((hq-o)@fw[:2]);tt_=(tt_-tt_.min())/np.ptp(tt_);G=np.array(ring);G[2:,:,2]+=.013*np.exp(-((tt_-.36)/.085)**2)[None];ww=[w[tr.query(p_)[1]] for p_ in G.reshape(-1,3)]
    v2=G.reshape(-1,3);f2=grid(4,30,True);n2=vnorm(v2,f2);f2,n2=orient(v2,f2,n2,np.r_[o,.02]);add('sole',v2,f2,ww,None,n2)
V_,F_,W_=B['body'];hw_=np.array([sum(v for k,v in w.items() if any(t in k for t in ('hand','index','middle','ring','pinky','thumb'))) for w in W_]);nr_=np.minimum(*[np.linalg.norm(V_-J['hand_'+q_],axis=1) for q_ in 'lr']);F_=F_[((hw_>.35)|(nr_<.085))[F_].all(1)];V_,F_,W_=simp(V_,F_,W_,1400)
from scipy.interpolate import RBFInterpolator as RBF_
HA={'d':dict(w=(893,535),ws=((793,530),(995,530)),index=((812,300),(805,185),(804,125),(803,55)),middle=((887,298),(888,160),(888,90),(887,18)),ring=((955,298),(968,190),(973,128),(976,62)),pinky=((1015,305),(1037,240),(1043,195),(1049,145)),thumb=((765,480),(728,395),(707,325),(682,245))),
    'p':dict(w=(250,545),ws=((152,540),(345,530)),index=((178,262),(168,195),(165,137),(165,58)),middle=((247,248),(248,168),(249,100),(249,18)),ring=((318,262),(324,195),(328,138),(329,58)),pinky=((375,290),(388,250),(393,205),(399,140)),thumb=((130,440),(95,355),(75,318),(58,242)))}
def smooth_hand(im_):   # 손금·마디 주름을 지우고 매끈한 살만 남긴다(손톱은 둔다)
    import cv2
    a=np.asarray(im_).astype(np.uint8);h=cv2.cvtColor(a,cv2.COLOR_RGB2HSV);skin=(h[...,1]>75);skin=cv2.morphologyEx(skin.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5)));nail=((h[...,1]<118)&(h[...,2]>165)).astype(np.uint8)&skin;nail=cv2.morphologyEx(nail,cv2.MORPH_OPEN,np.ones((7,7)));nail=cv2.GaussianBlur(cv2.dilate(nail,np.ones((9,9))).astype(np.float32),(0,0),2)[...,None];sk=skin.astype(np.float32)
    f=a.astype(np.float32);med=np.median(f[skin>0],0);g=np.where(skin[...,None]>0,f,med);c=g.copy()
    for k in range(3): c[...,k]=cv2.morphologyEx(g[...,k],cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(23,23)))
    w=cv2.GaussianBlur(sk,(0,0),9)+1e-3;b=cv2.GaussianBlur(c*sk[...,None],(0,0),9)/w[...,None];o=b*.72+med*.28   # 그늘은 부드럽게만
    out=np.where(skin[...,None]>0,o,f)*(1-nail)+f*nail;return Image.fromarray(np.clip(out,0,255).astype(np.uint8))
GLOVE=RC.get('glove',False);hi_=Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'hand_art.png')).convert('RGB').crop((140,0,940,470));sk_m=np.array([214,138,98.]);hi_=smooth_hand(hi_) if RC.get('hand_smooth',True) else hi_;hi_=hi_.resize((1600,940),Image.LANCZOS);ha_=np.asarray(hi_).astype(float);bgm=(np.abs(ha_-np.array([150,140,138])).sum(2)<70)|((ha_.max(2)-ha_.min(2))<45)
import cv2 as _cv;ii_=__import__('scipy.ndimage',fromlist=['x']).distance_transform_edt(_cv.dilate(bgm.astype(np.uint8),np.ones((7,7)))>0,return_distances=False,return_indices=True);ha_=ha_[ii_[0],ii_[1]];lo_=_cv.GaussianBlur(ha_.astype(np.float32),(0,0),38);ha_=ha_*(.22+.78*sk_m/np.maximum(lo_,30));ha_*=np.array(PAL['skin'])/sk_m
if GLOVE: l_=ha_@[.3,.59,.11];ha_=np.array(PAL['leather'])[None,None]*(.55+.75*(l_/np.median(l_)-.55))[...,None]
Image.fromarray(np.clip(ha_,0,255).astype(np.uint8)).save(OUT+'hand.png')
for sg,sx_ in (('l',1),('r',-1)):
    fc=F_[(V_[F_][:,:,0]*sx_>0).all(1)];u_=np.unique(fc);mp=-np.ones(len(V_),int);mp[u_]=np.arange(len(u_));v=V_[u_];f=mp[fc];w=[W_[k] for k in u_];n=vnorm(v,f);hj=J['hand_'+sg];U=nz(J['middle_01_'+sg]-hj);A=J['index_01_'+sg]-J['pinky_01_'+sg];A=nz(A-U*(A@U));Nn=np.cross(U,A)*sx_;q2=np.stack([(v-hj)@A,(v-hj)@U],1)
    src=[(0,0)];nm=['index','middle','ring','pinky','thumb'];hwv=q2[(q2[:,1]<.03)];src+=[(hwv[:,0].max() if len(hwv) else .03,.0),(hwv[:,0].min() if len(hwv) else -.03,.0)]
    for k in nm:
        for m_ in (1,2,3): p=J['%s_0%d_%s'%(k,m_,sg)]-hj;src.append((p@A,p@U))
        t3=np.array([d.get('%s_03_%s'%(k,sg),0) for d in w])>.5;c3=J['%s_03_%s'%(k,sg)]-hj;d3=nz(c3-(J['%s_02_%s'%(k,sg)]-hj));e=v[t3][np.argmax((v[t3]-hj)@d3)]-hj if t3.any() else c3+d3*.02;src.append((e@A,e@U))
    dots=(n@Nn);P_=v[f].mean(1);fd=(n[f].mean(1)@Nn)>0
    for side,mask in (('d',fd),('p',~fd)):
        T=HA[side];dst=[T['w'],T['ws'][0],T['ws'][1]]+[p for k in nm for p in T[k]];rb_=RBF_(np.array(src)*10,np.array(dst,float),kernel='thin_plate_spline',smoothing=.4);px=rb_(q2*10);uv=np.stack([px[:,0]/1120,px[:,1]/(470*1.4)],1).clip(.002,.998);add('hand',v,f[mask],w,uv,n,col=np.repeat(.95+.08*n[:,2:3],3,1))
import head;V1=head.build(add,grid,vnorm,nz,B,None,KX,RC,OUT,LITE,simp)
# ===== 가슴 금테·태양·깃 =====
fm=(CN[:,1]<-.15);ft=cKDTree(CV[fm][:,[0,2]]);FV,FN=CV[fm],CN[fm];FW=[CW[i] for i in np.where(fm)[0]]
def onf(x,z,h=0):
    d,i=ft.query(np.stack([np.atleast_1d(x),np.atleast_1d(z)],1),k=6);k=1/(d+.003);k/=k.sum(1)[:,None];y=(FV[i,1]*k).sum(1);n=nz((FN[i]*k[...,None]).sum(1));return np.stack([np.atleast_1d(x),y,np.atleast_1d(z)],1)+n*h,n,[FW[j[0]] for j in i]
def pl(pts,n):
    pts=np.array(pts,float);d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))];t=np.linspace(0,d[-1],n);return np.stack([np.interp(t,d,pts[:,i]) for i in (0,1)],1)
if ON('tabard_front'):
    for s_ in (1,-1):
        q=pl([(s_*.150,1.415),(s_*.152,1.34),(s_*.128,1.245),(s_*.098,1.185),(s_*.096,1.105)],26);q=gaussian_filter1d(q,1.0,axis=0,mode='nearest');p_,n_,w_=onf(q[:,0],q[:,1],.002);band(p_,n_,np.tile([-s_,0,0.],(len(q),1)),w_,.024,.011)
    q=pl([(-.100,1.118),(-.05,1.148),(0,1.160),(.05,1.148),(.100,1.118)],19);p_,n_,w_=onf(q[:,0],q[:,1],.003);band(p_,n_,np.tile([0,0,1.],(19,1)),w_,.024,.011)
if ON('emblem'):
    sc=(0,PARAM('emblem','z',1.325));ES=PARAM('emblem','size',1.);p0_,nn_,w0_=onf(0,sc[1],.0);nn_=nn_[0]
    for i in range(8):
        a=i*np.pi/4;R1=(.108 if i%2==0 else .088)*ES;dr=np.array([np.sin(a),np.cos(a)]);pr=np.array([dr[1],-dr[0]])
        pts=[(.020,0,.013),(.032,.0165,.004),(R1,0,.005),(.032,-.0165,.004)];Q=[onf(sc[0]+dr[0]*b_+pr[0]*c_,sc[1]+dr[1]*b_+pr[1]*c_,h_)[0][0] for b_,c_,h_ in pts];mid=onf(sc[0]+dr[0]*.040,sc[1]+dr[1]*.040,.016)[0][0]
        for t_,cc_ in (((0,1),1.08),((1,2),1.08),((2,3),.72),((3,0),.72)):
            tri=np.array([mid,Q[t_[0]],Q[t_[1]]]);n=np.cross(tri[1]-tri[0],tri[2]-tri[0]);f=[[0,1,2]] if n@nn_>0 else [[0,2,1]];add('gold',tri,f,w0_[0],np.zeros((3,2)),nz(np.tile(n*np.sign(n@nn_),(3,1))),col=np.full((3,3),cc_))
if ON('emblem'):
    dome(p0_[0],nn_,[(a_*(.5+.5*ES),b_) for a_,b_ in [(.036,.002),(.036,.012),(.031,.015),(.029,.013),(.024,.022),(.013,.028),(.0004,.030)]],w0_[0])
if ON('collar'):
    a_=np.linspace(-np.pi+.30,np.pi-.30,61);cw=(1+np.cos(a_))/2;tt9=np.linspace(0,1,14 if not LITE else 5)[:,None];cz=1.452+.076*tt9+(.018+.016*tt9)*cw[None];rr_=(.094+.010*tt9**2)*(1+.10*(1-cw))[None]
    G=np.stack([rr_*np.sin(a_)[None],-.030+rr_*np.cos(a_)[None]*1.0,cz],-1);CoW={'neck_01':.35,'spine_03':.65};plate.out=np.array([0,-.03,1.48]);plate(G,lambda i,j:CoW,PARAM('collar','mat','steel'),rim=PARAM('collar','rim',.0088)*(.72 if RC['art'].get('face_sheet') else 1),rims=(0,1,1,1))
# ===== 허리띠·앞자락 =====
p0=np.array([0,-.02,1.0]);p1=np.array([0,-.02,1.1])
S=np.linspace(-.014,.062,5); ths,R,fr0=measure(['cuirass','hose','gambeson'],p0,p1,np.array([0,-1.,0]),0,S,rmax=.26,only=['pelvis','spine_01','spine_02','thigh_l','thigh_r','hip_h_l','hip_h_r'])
R=np.maximum(R,R.max(0)*.98)+.012; plate.out=p0+[0,0,.03]
plate(rev(p0,fr0,S,ths,R+np.array([0,.004,.005,.004,0])[:,None]),lambda i,j:{'pelvis':.6,'spine_01':.4},'leather',closed=True,rims=(1,1,0,0),rim=.0042,rimmat='leather2')
yf=-.02-np.interp(0,ths,R[2]); yb=-.02+np.interp(np.pi,ths,R[2],period=2*np.pi)
def box(c,h,mat,W,bev=.3):
    c=np.array(c);V=[];F=[]
    prof=[(1-bev,1,1),(1,1-bev,1),(1,-(1-bev),1),(1-bev,-1,1),(-(1-bev),-1,1),(-1,-(1-bev),1),(-1,1-bev,1),(-(1-bev),1,1)]
    for yy,sc in [(h[1],1),(-h[1]*.5,1),(-h[1],.82)]:
        for a,b,_ in prof: V.append(c+[a*h[0]*sc,yy,b*h[2]*sc])
    V=np.array(V);F=list(grid(3,8,True)); F+=[[16,16+i,17+i] for i in range(1,7)]
    F+=[[0,1+i,i] for i in range(2,8)][:0]+[[0,i,i+1] for i in range(1,7)]
    F=np.array(F);V2=V[F].reshape(-1,3);F2=np.arange(len(V2)).reshape(-1,3);n=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3])
    fl=((V2.reshape(-1,3,3).mean(1)-c)*n).sum(1)<0;F2[fl]=F2[fl][:,::-1]
    add(mat,V2,F2,W)
pw={'pelvis':.6,'spine_01':.4}
box([0,yf-.008,1.024],[.054,.013,.049],'gold',pw);box([0,yf-.0165,1.024],[.034,.0115,.029],'leather2',pw);box([-.020,yf-.024,1.024],[.022,.007,.006],'gold',pw);
if not RC['art'].get('face_sheet'): box([.072,yf-.012,.975],[.020,.009,.062],'leather',pw);box([.066,yf-.014,1.026],[.026,.010,.030],'leather',pw)
body=np.concatenate([B[n][0] for n in ('hose','gambeson')])
def drape(sg):
    a,b=16,13;G=np.zeros((a,b,3))
    for i,zz in enumerate(np.linspace(1.0,.56,a)):
        for j,u in enumerate(np.linspace(-1,1,b)):
            hw=.082+.020*(i/(a-1)); x=u*hw; z2=zz-(1-abs(u))*.085*(i/(a-1))**3
            m=(abs(body[:,2]-z2)<.03)&(abs(body[:,0]-x)<.035); ys=body[m,1]
            base=(ys.min() if sg<0 else ys.max()) if len(ys) else np.nan
            G[i,j]=[x,base,z2]
    Y=G[:,:,1];g=np.nanmin(Y) if sg<0 else np.nanmax(Y); Y=np.where(np.isnan(Y),g,Y)
    Y=sg*np.maximum.accumulate(sg*Y,0); Y=gaussian_filter1d(gaussian_filter1d(Y,2,axis=1,mode='nearest'),1.5,axis=0,mode='nearest')
    G[:,:,1]=Y+sg*(.026+.012*np.linspace(0,1,a)[:,None]); G[0,:,1]=(yf if sg<0 else yb)
    c_=lambda z_:float(np.interp(-z_,-G[:,b//2,2],G[:,b//2,1]));cw_=chain('tab_f' if sg<0 else 'tab_b','pelvis',[(0,c_(z_),z_) for z_ in (.985,.80,.63)],(0,c_(.47),.47));w=lambda i,j:cw_(float(G[i,j,2]))
    plate.out=np.array([0,0,.8]); plate(G,w,'tabard',rim=.0115,uv=UVsc(a,b))
if ON('tabard'):
    drape(-1)
    if not ON('cape'): drape(1)

if ON('skirt'):
    en=PARAM('skirt','end',.70);a,b=18,49;gap=PARAM('skirt','gap',.16);th=np.linspace(gap,2*np.pi-gap,b);zz=np.linspace(1.005,en,a);S=np.linspace(1.005,min(en,.6),14)
    ths,R,fr_=measure(['hose','cuirass','gambeson'],np.array([0,-.02,0.]),np.array([0,-.02,1.]),np.array([0,-1.,0]),0,S[::-1],rmax=.34,only=['pelvis','thigh_l','thigh_r','hip_h_l','hip_h_r','spine_01']);R=np.maximum.accumulate(R[::-1],0);Rz=np.array([[np.interp(-z_,-S,c_) for z_ in zz] for c_ in R.T]).T
    fl=np.linspace(0,1,a)[:,None]*PARAM('skirt','flare',.055)*(1005/1000-en)/.3;Rq=at(ths,Rz,th)+.024+fl+.007*np.sin(th*9)[None]*np.linspace(0,1,a)[:,None];op=(np.abs(np.cos(th/1.0))*0)
    sgn_=np.sign(np.sin(th));dr_=.030*np.linspace(0,1,a)[:,None]**1.3*np.exp(-((np.minimum(th,2*np.pi-th)-gap)/.35)**2)[None]   # 앞 트임이 아래로 벌어진다
    tq=th[None]+sgn_[None]*dr_*3.2;G=np.stack([Rq*np.sin(tq),-.02-Rq*np.cos(tq),np.repeat(zz[:,None],b,1)-.012*np.cos(th)[None]*0],-1);yF=float(G[:,0,1].min());yB=float(G[:,b//2,1].max())
    wf=chain('tab_f','pelvis',[(0,-.02-Rq[int(a*t_),1],zz[int(a*t_)]) for t_ in (0,.34,.68)],(0,-.02-Rq[-1,1],en));wb=chain('tab_b','pelvis',[(0,-.02+Rq[int(a*t_),b//2],zz[int(a*t_)]) for t_ in (0,.34,.68)],(0,-.02+Rq[-1,b//2],en))
    def sw(i,j):
        c_=np.cos(th[j]);z_=float(G[i,j,2]);t_=i/(a-1);sd_='l' if np.sin(th[j])>0 else 'r';side=mixw({'pelvis':1.},{'thigh_'+sd_:1.},min(.75,t_*1.3));fb=wf(z_) if c_>0 else wb(z_);return mixw(side,fb,min(1.,abs(c_)**1.2*1.15))
    plate.out=np.array([0,-.02,.8]);plate(G,sw,'tabard',rim=.0088,uv=UVsc(a,b,4,1),rims=(0,1,1,1))
    for z0_,z1_ in PARAM('skirt','tiers',[]):   # 누빔 겹단
        a2=6;zq=np.linspace(z0_,z1_,a2);R2=np.array([[np.interp(-q,-zz,c_) for q in zq] for c_ in Rq.T]).T+.012+np.linspace(0,.012,a2)[:,None];tq2=np.repeat(tq[:1],a2,0);G2=np.stack([R2*np.sin(tq2),-.02-R2*np.cos(tq2),np.repeat(zq[:,None],b,1)],-1);plate(G2,lambda i,j:sw(int(np.argmin(abs(zz-zq[i]))),j),'tabard',rim=.0045,uv=UVsc(a2,b,4,1),rims=(0,1,0,0),rimmat='cloth')
# ===== 망토 =====
if ON('cape'):
    a,b=(26,23);ln=PARAM('cape','end',.30);G=np.zeros((a,b,3));bk=CV[CN[:,1]>.2]
    for i,t in enumerate(np.linspace(0,1,a)):
        z_=1.470-(1.470-ln)*t;hw=np.interp(t,[0,.12,.45,1],[.150,.205,.245,.330])
        for j,u in enumerate(np.linspace(-1,1,b)):
            x=u*hw;q=bk[(abs(bk[:,2]-max(z_,1.02))<.03)];y0=(q[:,1].max() if len(q) else .10)+.048
            G[i,j]=[x,y0-.085*abs(u)**2.2*(1-.45*t)+.055*t+.016*np.cos(u*np.pi*3.5)*t**.7,z_-.03*abs(u)*t]
    G[:,:,1]=gaussian_filter1d(G[:,:,1],1.5,axis=0,mode='nearest');cp=chain('cape','spine_03',[(0,G[1,b//2,1],1.42),(0,G[int(a*.38),b//2,1],1.06),(0,G[int(a*.66),b//2,1],.74)],(0,G[-1,b//2,1],ln));plate.out=np.array([0,-.3,.9]);plate(G,lambda i,j:cp(float(G[i,j,2])),'cape',rim=.0095,uv=UVsc(a,b),rims=(0,1,1,1))
    for sx_ in (1,-1): p_=np.array([[sx_*.150,-.005,1.475],[sx_*.158,.05,1.485],[sx_*.150,.10,1.470]]);tube(gaussian_filter1d(np.repeat(p_,4,0),1,axis=0),{'spine_03':.6,'clavicle_'+('l' if sx_>0 else 'r'):.4},.013,'gold',k=6)
# ===== 투구 =====
HK=PARAM('helmet','kind',None)
if HK:
    hc2=np.array([0,-.060,1.668]);HW_={'head':1.};az_=np.linspace(0,2*np.pi,36,endpoint=False)
    def hel(ph,rx,ry,rz,dz=0): return np.stack([hc2+[rx*np.sin(p)*np.sin(a),-ry*np.sin(p)*np.cos(a),rz*np.cos(p)+dz] for p in ph for a in az_]).reshape(len(ph),36,3)
    plate.out=hc2
    if HK in('kettle','morion'):
        rz_=.158 if HK=='kettle' else .190;D_=hel(np.radians(np.linspace(1,86,11)),.134,.152,rz_);plate(D_*KX,lambda i,j:HW_,'steel',closed=True,rims=(0,1,0,0),rim=.0085)
        B_=np.array([[D_[-1,j]+nz((D_[-1,j]-hc2)*[1,1,0])*q*(.085 if HK=='kettle' else .062+.030*abs(np.cos(a)))+[0,0,(-.034*q if HK=='kettle' else -.012*q+.050*q*abs(np.cos(a))**3-.022*q*(1-abs(np.cos(a))))] for j,a in enumerate(az_)] for q in (0,.35,.7,1.)]);plate.out=hc2-[0,0,.4];plate(B_*KX,lambda i,j:HW_,'steel',closed=True,rims=(0,1,0,0),rim=.0075)
        t_=np.linspace(-1.25,1.25,21) if HK=='morion' else np.linspace(-1.35,1.35,21);p_=np.stack([0*t_,-hc2[1]*-1+.152*np.sin(t_)*-1,hc2[2]+rz_*np.cos(t_)],1);p_[:,1]=hc2[1]-.152*np.sin(t_);n_=nz((p_-hc2)/[1,.152**2/.0231,1]);ch=.046*np.cos(t_*.95)**.7+.006 if HK=='morion' else np.full(21,.010)
        for s_ in (1,-1):
            g_=np.stack([p_+[s_*.011,0,0]-n_*.004,p_+n_*ch[:,None]*.75+[s_*.007,0,0],p_+n_*ch[:,None]]);v=(g_*KX).reshape(-1,3);f=grid(3,21);n=vnorm(v,f)
            if (n[:,0]*s_).sum()<0:f=f[:,::-1];n=-n
            add('steel' if HK=='morion' else 'gold',v,f,HW_,np.zeros((63,2)),n)
    if HK=='close':
        zz=np.linspace(0,1,15);pr=np.interp(zz,[0,.05,.16,.34,.55,.75,.92,1],[.02,.40,.74,.97,1.03,1.0,.86,.92]);zv=1.838-.345*zz;fr_=1+.20*np.interp(zz,[0,.30,.52,.78,1],[0,.15,1,.9,.15])[:,None]*np.clip(np.cos(az_),0,1)[None]**5
        G=np.stack([hc2[0]+.135*pr[:,None]*np.sin(az_),hc2[1]-.155*pr[:,None]*fr_*np.cos(az_),np.repeat(zv[:,None],36,1)],-1);plate.out=hc2;plate(G*KX,lambda i,j:HW_,'steel',closed=True,rims=(0,1,0,0),rim=.0105)
        def ong(a,z_,h=.004):
            k=np.interp(-z_,-zv,np.arange(15));i=int(min(k,13));f=k-i;q=a/(2*np.pi)*36%36;j=int(q);g=q-j;c=lambda i,j:G[i,j%36];p=(c(i,j)*(1-g)+c(i,j+1)*g)*(1-f)+(c(i+1,j)*(1-g)+c(i+1,j+1)*g)*f;return p+nz((p-hc2)*[1,1,.2])*h
        for a0,a1,z_,hh in ((.10,.95,1.662,.0095),(-.95,-.10,1.662,.0095),(.12,.55,1.585,.004),(-.55,-.12,1.585,.004),(.12,.50,1.562,.004),(-.50,-.12,1.562,.004)):
            a_=np.linspace(a0,a1,9);g_=np.array([[ong(x,z_+d+.010*(abs(x)-.3)*(hh>.005),.0028) for x in a_] for d in (hh,-hh)]);v=(g_*KX).reshape(-1,3);f=grid(2,9);n=vnorm(v,f)
            if ((v-hc2)*n).sum()<0:f=f[:,::-1];n=-n
            add('slit',v,f,HW_,np.zeros((18,2)),n)
        for path in ([ong(0,z_,.002) for z_ in np.linspace(1.835,1.51,22)],[ong(x,1.690+.012*abs(x),.002) for x in np.linspace(-1.5,1.5,23)]): p_=np.array(path);band(p_*KX,nz((p_-hc2)*[1,1,.5]),np.tile([1,0,0] if abs(p_[0,0]-p_[-1,0])<.01 else [0,0,1],(len(p_),1)),HW_,.020,.008)
    if PARAM('helmet','plume',None):
        for k_ in range(9 if not LITE else 5):
            a0=(k_-4)*.24 if not LITE else (k_-2)*.45;t=np.linspace(0,1,9 if not LITE else 5);p_=np.stack([np.sin(a0)*.13*t**.7,hc2[1]-.05+.36*t**1.4,1.825+.21*np.sin(t*2.2)-.02*abs(a0)*t],1);wd=.044*np.interp(t,[0,.25,.7,1],[.5,1,.8,.05]);T=nz(np.gradient(p_,axis=0));X_=nz(np.cross(T,[0,0,1.]+T*.01+1e-5));O_=np.cross(X_,T);q=np.linspace(0,2*np.pi,6,endpoint=False);g_=p_[:,None]+wd[:,None,None]*(np.cos(q)[None,:,None]*X_[:,None]+.8*np.sin(q)[None,:,None]*O_[:,None]);v=(g_*KX).reshape(-1,3);f=grid(len(t),6,True);n=vnorm(v,f);c_=np.repeat(p_*KX,6,0)
            if ((v-c_)*n).sum()<0:f=f[:,::-1];n=-n
            add('plume',v,f,HW_,np.stack([np.tile(np.arange(6)*.1,len(t)),np.repeat(t,6)],1),n,col=np.repeat(np.repeat(np.linspace(.7,1.12,len(t)),6)[:,None],3,1))
for sd,sx in (('l',1),('r',-1)):
    j=lambda n:J[n+'_'+sd]*[1,1,1]
    M=np.array([sx,1,1.])
    if ON('pauldron'):
        # ===== 어깨 세 겹 =====
        sh=j('upperarm')+np.array([0,0,.016]); el=j('lowerarm'); d=nz(el-sh)
        fr1=frame(sh,el,np.array([sx*.75,0,.66]))
        plate.out=sh-np.array([sx*.03,0,.05])
        th=np.linspace(-np.radians(112),np.radians(112),31)
        shp=1-.10*(np.abs(th)/th.max())**3
        def lame(prof,wt,mat,rim):
            prof=np.array(prof);t=np.linspace(0,1,len(prof));tt=np.linspace(0,1,9)
            from scipy.interpolate import PchipInterpolator as PC
            s=PC(t,prof[:,0])(tt);r=PC(t,prof[:,1])(tt)
            s2=s[:,None]+np.zeros((9,31)); s2=s2-(.050*(np.abs(th)/th.max())**1.15)[None,:]*np.linspace(0,1,9)[:,None]
            d_,x,y=fr1;rr=r[:,None]*shp[None,:]
            G=sh+s2[...,None]*d_+rr[...,None]*(np.cos(th)[None,:,None]*x+np.sin(th)[None,:,None]*y*1.06)
            plate(G,lambda i,k:wt,mat,rim=rim,uv=UVsc(9,31,2,1),thick=.008)
            return G
        k=1.0
        if not PARAM('pauldron','single',False): lame([(.030,.118),(.095,.126),(.160,.140)],{'upperarm_'+sd:.9,'clavicle_'+sd:.1},'blue',.0115)
        G=lame([(x_,y_*PARAM('pauldron','size',1.0)) for x_,y_ in ([(-.108,.066),(-.096,.096),(-.055,.130),(.005,.152),(.068,.170)] if not RC['art'].get('face_sheet') else [(-.098,.080),(-.078,.110),(-.035,.140),(.025,.157),(.088,.160)])],{'upperarm_'+sd:.5,'clavicle_'+sd:.5},'steel',.0135 if not RC['art'].get('face_sheet') else .0092)
        CW2={'upperarm_'+sd:.5,'clavicle_'+sd:.5}
        # 금 단추
        front=min((G[7,2],G[7,28]),key=lambda v:v[1]);nn=nz(front-sh+np.array([-sx*.03,-.06,0]));dome(front-nn*.004,nn,[(.040,-.01),(.040,.010),(.033,.014),(.022,.013),(.019,.022),(.010,.029),(.0004,.031)],CW2)
    if ON('vambrace'):
        # ===== 팔뚝 =====
        e,wr=j('lowerarm'),j('hand');L=np.linalg.norm(wr-e);S=np.linspace(.055,L-.022,10)
        ths,R,f2=measure(['gambeson','body'],e,wr,np.array([sx,0,.3]),0,S,rmax=.09,only=['lowerarm_'+sd,'forearm_tw_'+sd,'elbow_h_'+sd,'wrist_h_'+sd])
        t=np.linspace(0,1,10)[:,None]; R=np.maximum(R,.040)+.014+.020*(1-t)**2+.010*t**4; plate.out=(e+wr)/2
        LW={'lowerarm_'+sd:.6,'forearm_tw_'+sd:.4}
        G=rev(e,f2,S,ths,R);plate(G,lambda i,k:LW,PARAM('vambrace','mat','steel'),closed=True,rim=.0105*PARAM('vambrace','rim',1.),uv=UVsc(10,48,3,1))
    if ON('cuff'):
        e,wr=j('lowerarm'),j('hand');L=np.linalg.norm(wr-e);ths,R,f2=measure(['gambeson','body'],e,wr,np.array([sx,0,.3]),0,np.linspace(L*.45,L*.95,8),rmax=.09,only=['lowerarm_'+sd,'forearm_tw_'+sd,'elbow_h_'+sd,'wrist_h_'+sd]);plate.out=(e+wr)/2
        for a_,b_ in ((.60,.86),):
            S=np.linspace(L*a_,L*b_,5);Rq=np.stack([[np.interp(q,np.linspace(L*.45,L*.95,8),c_) for q in S] for c_ in R.T],1)+.011;plate(rev(e,f2,S,ths,Rq),lambda i,k:{'lowerarm_'+sd:.5,'forearm_tw_'+sd:.5},'blue',closed=True,rim=.0095,uv=UVsc(5,48,2,1))
    if ON('greave'):
        # ===== 정강이·무릎 =====
        kn,an=j('calf'),j('foot');L=np.linalg.norm(an-kn);S=np.linspace(.060,L-.055,14)
        only=['calf_'+sd,'knee_h_'+sd,'ankle_h_'+sd,'foot_'+sd]
        ths,R,f3=measure(['hose','boots_tall'],kn,an,np.array([0,-1.,0]),0,S,rmax=.13,only=only)
        t=np.linspace(0,1,14);plate.out=(kn+an)/2;KW={'calf_'+sd:1.}
        ab=np.abs(ths);top=.045+.060*np.clip(1-ab/1.0,0,1)+.012*(ab>1.0);S2=top[None]+(L-.022-top)[None]*t[:,None]
        Rg=PARAM('greave','size',1.)*np.interp(t,[0,.28,.78,1],[.092,.090,.061,.080])[:,None]*(1+.16*np.clip(1-ab/.42,0,1))[None]*(1-.06*np.clip((ab-1.6)/1.5,0,1))[None]
        d3,x3,y3=f3;G=kn+S2[...,None]*d3+Rg[...,None]*(np.cos(ths)[None,:,None]*x3+np.sin(ths)[None,:,None]*y3);plate(G,lambda i,k:KW,'steel',closed=True,rim=.0120,uv=UVsc(14,48,3,2))
        S=np.linspace(-.075,.070,11);ths,R,_=measure(['hose'],kn,an,np.array([0,-1.,0]),0,S,rmax=.13,only=['calf_'+sd,'thigh_'+sd,'knee_h_'+sd])
        a=np.linspace(-1.25,1.25,23);S=np.linspace(-.085,.085,11);pa=1-np.abs(a)/1.25;RR=at(ths,R,a)*0+.088*PARAM('greave','size',1.)+.040*pa[None]*(1-np.abs(S)/.085)[:,None]+.004
        S2=S[:,None]*(.42+.58*pa)[None,:]+.006;d3,x3,y3=f3
        G=kn+S2[...,None]*d3+RR[...,None]*(np.cos(a)[None,:,None]*x3+np.sin(a)[None,:,None]*y3); plate.out=kn
        plate(G,lambda i,k:{'thigh_'+sd:.5*(1-i/10)+.2,'calf_'+sd:.8-.5*(1-i/10)},'steel',rim=.0105,uv=UVsc(11,23,2,1))
    if ON('tasset'):
        # ===== 허벅지 옆판 두 겹 =====
        hp=j('thigh');S=np.linspace(-.03,.25,15);ths,R,f4=measure(['hose','gambeson'],hp,kn,np.array([sx,-.25,0]),0,S,rmax=.17,only=['thigh_'+sd,'pelvis','hip_h_'+sd])
        for s0,s1,ex,wt,ma in ((.085,.225,.020,.85,'steel'),(-.01,.125,.036,.62,'steel')):
            a=np.linspace(-1.05,1.05,19);ss=np.linspace(s0,s1,8);Rq=np.stack([[np.interp(s_,S,c_) for s_ in ss] for c_ in at(ths,R,a).T],1)
            S2=ss[:,None]+(.030*(1-(np.abs(a)/1.05)))[None,:]*np.linspace(0,1,8)[:,None]
            Rq=Rq+ex+.018*np.linspace(0,1,8)[:,None]; d4,x4,y4=f4; plate.out=hp+d4*.1
            plate(hp+S2[...,None]*d4+Rq[...,None]*(np.cos(a)[None,:,None]*x4+np.sin(a)[None,:,None]*y4),lambda i,k,wt=wt:{'thigh_'+sd:wt,'pelvis':1-wt},ma,rim=.0105,uv=UVsc(8,19,2,1),rims=(0,1,1,1))
# ===== 내보내기(고도 좌표: x, z, -y) =====
TOT=[]
def dump(P,fn,skin=True):
    o={}
    for mat,L in P.items():
        V=[];N=[];U=[];F=[];Bn=[];Ww=[];U2=[];C=[];k=0
        for v,f,n,u,w,u2,co in L:
            U2.append(u2);C.append(co)
            V.append(v);N.append(n);U.append(u);F.append(f+k);k+=len(v)
            for d in w:
                it=sorted(d.items(),key=lambda t:-t[1])[:4];s=sum(x[1] for x in it);it+=[('pelvis',0)]*(4-len(it))
                Bn+= [x[0] for x in it];Ww+=[round(x[1]/s,4) for x in it]
        V=np.concatenate(V);N=np.concatenate(N);U=np.concatenate(U);F=np.concatenate(F)
        g=lambda a:np.stack([a[:,0],a[:,2],-a[:,1]],1).round(5).ravel().tolist()
        o[mat]={'v':g(V),'n':g(N),'u':U.round(4).ravel().tolist(),'u2':np.concatenate(U2).round(4).ravel().tolist(),'c':np.clip(np.concatenate(C),0,1.3).round(3).ravel().tolist(),'i':F[:,::-1].ravel().tolist(),'b':Bn,'w':Ww}   # 고도는 시계 방향이 앞면
        TOT.append(len(F))
    json.dump(o,open(fn,'w'))
import fit as FT
FIT={**FT.D0,**(RC.get('fit') or {})};J1=FT.joints(J,FIT)
if not LITE:   # 맞추기 전 모양을 남긴다
    vs=[];fs_=[];ws=[];k_=0
    for L_ in P.values():
        for t_ in L_: vs.append(t_[0]);fs_.append(np.asarray(t_[1])+k_);ws+=list(t_[4]);k_+=len(t_[0])
    np.savez(OUT+'canon.npz',V=np.concatenate(vs),F=np.concatenate(fs_),g=np.array(FT.pack(ws),dtype=object),J=np.array({k:np.array(v) for k,v in J.items()},dtype=object))
if RC.get('fit'):
    CK={'cape':'spine_03','tab_f':'pelvis','tab_b':'pelvis'}
    for m_ in P:
        N_=[]
        for v_,f_,n_,u_,w_,u2_,c_ in P[m_]:
            w2=[{CK.get(k.rsplit('_',1)[0],k):x for k,x in d.items()} if any(k.rsplit('_',1)[0] in CK for k in d) else d for d in w_];g_=FT.pack(w2);v2=FT.warp(v_,g_,J,FIT);e_=1e-3;n2=nz(FT.warp(v_+n_*e_,g_,J,FIT)-v2);N_.append((v2,f_,n2,u_,w_,u2_,c_))
        P[m_]=N_
    for c_ in CHAIN.values():
        for k_ in ('pts',):
            A_=np.array(c_[k_]+[c_['end']]);A_[:,1]=FT.zmap(A_[:,1],FIT);c_['pts']=A_[:-1].tolist();c_['end']=A_[-1].tolist()
dump(P,OUT+'armor.json')
json.dump({k:[float(v[0]),float(v[2]),-float(v[1])] for k,v in J1.items()},open(OUT+'joints.json','w'))
json.dump(CHAIN,open(OUT+'chains.json','w'))

P={}
R0={'x':1.}
if ON('shield'):
    # ===== 방패와 칼(원화 그림을 그대로 쓴다) =====
    P={}
    art=Image.open(RC['art']['body']).convert('RGB');A=np.asarray(art).astype(float)
    def sil(x0,x1,y0,y1):
        c=A[y0:y1,x0:x1];bg=np.median(np.concatenate([c[:,:3].reshape(-1,3),c[:,-3:].reshape(-1,3)]),0);d=np.abs(c-bg).sum(2)>42
        return d
    SHART=PARAM('shield','art',None);BOSS=None
    if SHART:   # 방패만 따로 그린 원화(정면·옆·뒤): 정면 윤곽으로 판을 만들고 앞뒤 그림을 그대로 입힌다
        import sheets,cv2;si=cv2.cvtColor(cv2.imread(SHART),cv2.COLOR_BGR2RGB);SG,_=sheets.split(si,3,26,True);SF=max((SG[0],SG[-1]),key=lambda g:0) if len(SG)<3 else SG[0];SB=SG[-1];pd=6
        def cutv(g):
            q=si[g[1]-pd:g[3]+pd,g[0]-pd:g[2]+pd].copy();mk=g[4][g[1]-pd:g[3]+pd,g[0]-pd:g[2]+pd];from scipy.ndimage import distance_transform_edt as ed;mk=cv2.erode(mk.astype(np.uint8),np.ones((3,3)))>0;ii=ed(~mk,return_distances=False,return_indices=True);return q[ii[0],ii[1]],mk
        fa,fm=cutv(SF);ba,bm=cutv(SB);hh_=548;ww_=int(fa.shape[1]*hh_/fa.shape[0]);A=cv2.resize(fa,(ww_,hh_),interpolation=cv2.INTER_AREA).astype(float);FM_=cv2.resize(fm.astype(np.uint8),(ww_,hh_),interpolation=cv2.INTER_NEAREST)>0;sil=lambda a,b,c,d:FM_[c:d,a:b]
        gd=(A[...,0]>A[...,2]*1.5)&(A.sum(2)>190);dt_=cv2.distanceTransform(gd.astype(np.uint8),cv2.DIST_L2,5);dt_[:int(.2*hh_)]=0;dt_[int(.62*hh_):]=0;dt_[:,:int(.3*ww_)]=0;dt_[:,int(.7*ww_):]=0;by_,bx_=np.unravel_index(dt_.argmax(),dt_.shape);BOSS=(by_,bx_,dt_.max()*1.05) if dt_.max()>.07*ww_ else None;print('방패: 정면 %dx%d, 가운데 장식 %s, 보인 방향 %d'%(SF[2]-SF[0],SF[3]-SF[1],BOSS,len(SG)))
    x0,x1,y0,y1=(0,ww_,0,hh_) if SHART else PARAM('shield','front',[208,442,645,990]);d=sil(x0,x1,y0,y1);rows=[i for i in range(d.shape[0]) if d[i].sum()>6];
    bx=[(np.where(d[i])[0].min(),np.where(d[i])[0].max()) for i in rows];cx=(min(b[0] for b in bx)+max(b[1] for b in bx))/2
    hw=gaussian_filter1d(np.array([(b[1]-b[0])/2 for b in bx],float),2);H=PARAM('shield','height',.76);sc=H/len(rows)
    a,b=(12,7) if LITE else (76,50);ri=np.linspace(0,len(rows)-1,a);h=np.interp(ri,range(len(rows)),hw);h[0]=max(h[0],6)
    # 좌표: x=가로(팔뚝 방향은 나중에 돌림), z=위아래, -y=바깥
    Gs=np.zeros((a,b,3));U=np.zeros((a,b,2));W_=max(h)
    for i in range(a):
        for k_,u in enumerate(np.linspace(-1,1,b)):
            X=u*h[i]*.985;Gs[i,k_]=[X*sc,-.060*(1-(X/W_)**2)-.02*np.sin(np.pi*i/(a-1)),H/2-ri[i]*sc];U[i,k_]=[(cx+X)/(x1-x0),(rows[0]+ri[i])/(y1-y0)]
    if not LITE:
        c_=A[y0:y1,x0:x1];gm=((c_[...,0]>c_[...,2]*1.25)&(c_.sum(2)>190)).astype(float);from scipy.ndimage import gaussian_filter,map_coordinates as mc;gm=gaussian_filter(gm,1.0)*np.clip(gaussian_filter(gm,4.5)*1.9-.55,0,1);gm=gaussian_filter(gm,1.2);lu=gaussian_filter(c_.mean(2),1.2)-gaussian_filter(c_.mean(2),14)
        w_=mc(gm,[U[...,1]*(y1-y0),U[...,0]*(x1-x0)],order=1)*.0105+np.clip(mc(lu,[U[...,1]*(y1-y0),U[...,0]*(x1-x0)],order=1),-30,40)*.00007;bs_=BOSS if SHART else (122,117,26);cyy,cxx=(U[...,1]*(y1-y0)-(bs_ or (0,0,1))[0]),(U[...,0]*(x1-x0)-(bs_ or (0,0,1))[1]);w_=w_+(.014*np.clip(1-(cyy**2+cxx**2)/bs_[2]**2,0,1)**.6 if bs_ else 0);ee=np.minimum(np.minimum(np.arange(a),a-1-np.arange(a))[:,None]/2,np.minimum(np.arange(b),b-1-np.arange(b))[None]/2);Gs[...,1]-=w_*np.clip(ee,0,1)
    yb_=-.020
    for z_ in (.10,-.10): box([0,yb_+.018,z_-.0],[.040,.010,.020],'steel',R0)
    tt=np.linspace(-1,1,13);tube([[0.,yb_+.022+.034*(1-t_**4),.095*t_] for t_ in tt],R0,.0135,'leather',up=[1,0,0],k=8)
    Vs=Gs.reshape(-1,3);Fs=grid(a,b);n=vnorm(Vs,Fs)
    if n[:,1].sum()>0:Fs=Fs[:,::-1];n=-n
    R0={'x':1.};add('sh_front',Vs,Fs,R0,U.reshape(-1,2),n);add('sh_back',Vs+[0,.022,0],Fs[:,::-1],R0,U.reshape(-1,2),-n)
    loop=np.concatenate([Gs[0],Gs[1:,-1],Gs[-1,::-1],Gs[-2:0:-1,0]])+[0,.011,0];keep=[0]
    for i in range(1,len(loop)):
        if np.linalg.norm(loop[i]-loop[keep[-1]])>.012:keep.append(i)
    tube(loop[keep],R0,.0110 if SHART else .0165,closed=True,up=[0,1,.01],k=6)
    if SHART:
        for nm_,im_ in(('sh_front',fa),('sh_back',ba)): Image.fromarray(im_).resize((936,1380),Image.LANCZOS).save(OUT+nm_+'.png')
    else:
        art.crop((x0,y0,x1,y1)).resize((936,1380),Image.LANCZOS).filter(ImageFilter.UnsharpMask(3,90,2)).save(OUT+'sh_front.png')
        qx=PARAM('shield','back_x',614);bx0=art.crop((qx,y0,qx+x1-x0,y1));bx0.resize((936,1380),Image.LANCZOS).save(OUT+'sh_back.png')
    dump(P,OUT+'shield.json')
P={}
if ON('sword'):
    # 원화 칼: 정면 윤곽과 옆 두께를 따라 깎고, 원화 그림을 입힌다(단위 = 네 배로 키운 원화 점)
    ox,oy=PARAM('sword','origin',[960,635]);C0=PARAM('sword','center',257.);SC=PARAM('sword','length',.92)/1315;GY=1040.
    art=Image.open(RC['art']['body']).convert('RGB');art.crop((ox-5,oy-5,ox+125,oy+340)).resize((780,2070),Image.LANCZOS).filter(ImageFilter.UnsharpMask(4,110,2)).save(OUT+'sword.png')
    tu=lambda x,y:np.stack([(np.asarray(x)+C0+20)/520.,(np.asarray(y)+20)/1380.],-1)
    def solid(R3,UV,closed=True,flat=True,shade=None):   # R3[줄,칸]=(x,두께방향,y)
        a,b,_=R3.shape;V=np.stack([R3[...,0]*SC,R3[...,1]*SC,(GY-R3[...,2])*SC],-1).reshape(-1,3);F=grid(a,b,True);V2=V[F].reshape(-1,3);U=UV.reshape(-1,2)[F].reshape(-1,2);F2=np.arange(len(V2)).reshape(-1,3);n=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);ax=V.reshape(a,b,3).mean(1);cc=np.repeat(ax,b,0)[F].mean(1);d=V2.reshape(-1,3,3).mean(1)-cc
        fl=(n*d).sum(1)<0;F2[fl]=F2[fl][:,::-1];n[fl]*=-1;n=nz(n);N=np.repeat(n,3,0) if flat else None
        if not flat: q=vnorm(V,F);q*=np.sign((q*(V-np.repeat(ax,b,0))).sum(1))[:,None];N=q[F].reshape(-1,3)
        add('sword',V2,F2,R0,U,N,col=np.repeat(np.clip(.80+.30*np.abs(N[:,1:2])+.06*N[:,2:3],.6,1.12),3,1))
    # 날: 마름모 단면에 날 세운 자리
    yb=np.array([1,30,65,100,135,170,205,300,450,600,690,730,762,782,800,822.]);hx=np.interp(yb,[0,60,130,205,400,600,690,740,782,815,822],[2,47,80,100,97,88,87,94,104,76,70]);hy=np.interp(yb,[0,60,135,205,780,822],[1,10,19,25,27,24])
    q=[(-1,0),(-.80,-.52),(0,-1),(.80,-.52),(1,0),(.80,.52),(0,1),(-.80,.52)];hx=hx*PARAM('sword','width',1.0);R3=np.array([[(hx[i]*u,hy[i]*v,yb[i]+(0 if abs(u)<.9 else 0)) for u,v in q] for i in range(len(yb))]);solid(R3,tu(R3[...,0]*.97/PARAM('sword','width',1.0),R3[...,2]))
    # 코등이: 가로로 깎는다
    xg=np.array([-206,-200,-184,-150,-115,-70,-36,0,36,70,115,150,184,200,206.]);ax_=np.abs(xg);top=np.interp(ax_,[0,36,70,115,150,184,200,206],[771,800,818,824,812,794,790,812]);bot=np.interp(ax_,[0,70,115,150,184,200,206],[896,884,870,878,898,898,872]);dp=np.interp(ax_,[0,40,80,150,190,206],[56,46,30,27,31,22])
    R3=[]
    for i in range(15):
        t_,b_=top[i],bot[i];h_=b_-t_;R3.append([(xg[i],-dp[i]*.45,t_),(xg[i],-dp[i],t_+h_*.24),(xg[i],-dp[i],b_-h_*.24),(xg[i],-dp[i]*.45,b_),(xg[i],dp[i]*.45,b_),(xg[i],dp[i],b_-h_*.24),(xg[i],dp[i],t_+h_*.24),(xg[i],dp[i]*.45,t_)])
    R3=np.array(R3);R3=np.concatenate([R3[:1]*[1,0,0]+[0,0,842],R3,R3[-1:]*[1,0,0]+[0,0,842]]);solid(R3,tu(np.clip(R3[...,0],-198,198),np.clip(R3[...,2],np.r_[842,top,842][:,None]+5,np.r_[842,bot,842][:,None]-5)))
    def turn(ys,hw,dp,k,flat,wrap=.92):
        th=np.linspace(0,2*np.pi,k,endpoint=False)+(np.pi/k if flat else 0);R3=np.array([[(hw[i]*np.cos(t),dp[i]*np.sin(t),ys[i]) for t in th] for i in range(len(ys))]);tx=(1-np.abs(((th/np.pi)%2)-1)*2)*-1 if not flat else np.cos(th);solid(R3,np.stack([tu(np.array(hw)[i]/np.array(gw_)[i]*0+tx*np.array(gw_)[i]*wrap,np.full(k,ys[i])) for i in range(len(ys))]),flat=flat)
    gw_=[66,68,68,62];turn([878,884,904,911],[60,64,64,54],[48,52,52,44],12 if not LITE else 8,False)
    n_=14 if not LITE else 4;ys=np.linspace(909,1168,n_);gw_=np.interp(ys,[909,1168],[57,47]);wv=1+(.05*np.sin((ys-909)/259*2*np.pi*3.5) if not LITE else 0);turn(ys,gw_*.68*wv,np.interp(ys,[909,1168],[36,32])*wv,12 if not LITE else 7,False)
    gw_=[52,53,53];turn([1166,1172,1192],[44,48,46],[36,40,38],10 if not LITE else 7,False)
    gw_=[53,83,80,50,2];turn([1192,1230,1240,1306,1315],[50,76,74,44,1],[40,62,60,36,1],8,True)
    dump(P,OUT+'sword.json')
WP=PARAM('weapon','kind',None)
if WP=='art':
    import propkit;P={};c_=RC['parts']['weapon'];V,F,UV,tex=propkit.sheet(c_['art'],c_['length'],c_.get('faces',500 if LITE else 2600) if not LITE else 420,c_);cv=propkit.cv2;cv.imwrite(OUT+'sword.png',cv.cvtColor(tex,cv.COLOR_RGB2BGR))
    gy=c_['grip'] if c_['length']<1.5 else max(c_['grip'],1-c_.get('below',.85)/c_['length'])   # 긴 자루: 손 아래로 85cm 넘게 내려가면 땅을 뚫으므로 쥐는 자리를 내려 잡는다
    V=np.asarray(V,float);V=np.stack([V[:,0],-V[:,2],V[:,1]-(.5-gy)*c_['length']],1)
    mid=np.abs(V[:,2])<.06
    for w9 in (.1,.16,.25,.4):
        if mid.sum()>=8: break
        mid=np.abs(V[:,2])<w9   # 가벼운 모델은 점이 드물어 넓혀 잰다
    gd=max(np.ptp(V[mid,0]),np.ptp(V[mid,1]));gk=np.clip(c_.get('grip_d',.029)/gd,.38,1.);gw=np.clip((c_.get('grip_len',.105 if c_['length']<1.5 else .62)-np.abs(V[:,2]+.005))/(.028 if c_['length']<1.5 else .22),0,1);gw=gw*gw*(3-2*gw);V[:,:2]*=(1-(1-gk)*gw)[:,None];print('손잡이 굵기 %.0f→%.0fmm'%(gd*1000,gd*gk*1000));N=vnorm(V,F);N*=np.sign((np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])*N[F[:,0]]).sum() or 1)
    V2=V[F].reshape(-1,3);n=np.repeat(nz(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])),3,0);n=nz(n*.5+N[F].reshape(-1,3)*.5);F2=np.arange(len(V2)).reshape(-1,3);add('sword',V2,F2,{'x':1.},np.stack([UV[:,0],1-UV[:,1]],1)[F].reshape(-1,2),n,col=np.repeat(np.clip(.84+.24*np.abs(n[:,1:2]),.6,1.1),3,1));dump(P,OUT+'sword.json')
    WP=None
if WP:
    P={}
    def loft(zs,hx,hy,mat,k=4,x0=0,rot=0):
        q=np.linspace(0,2*np.pi,k,endpoint=False)+rot;R3=np.array([[(x0+hx[i]*np.cos(a),hy[i]*np.sin(a),zs[i]) for a in q] for i in range(len(zs))]);V=R3.reshape(-1,3);F=grid(len(zs),k,True);V2=V[F].reshape(-1,3);F2=np.arange(len(V2)).reshape(-1,3);n=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);c=V2.reshape(-1,3,3).mean(1)-[x0,0,0];fl=(n*c*[1,1,0]).sum(1)<0;F2[fl]=F2[fl][:,::-1];n[fl]*=-1;add(mat,V2,F2,R0,np.stack([V2[:,0]*3,V2[:,2]*3],1),np.repeat(nz(n),3,0))
    pole=lambda a,b,rr,mat='wood':tube([[0.,0.,z] for z in np.linspace(a,b,9)],R0,rr,mat,up=[1,0,0],k=8)
    if WP in('spear','banner'):
        pole(-.80,1.22,.0165);L0=1.20;loft([L0-.05,L0-.02,L0+.03,L0+.05],[.020,.030,.026,.018],[.020,.030,.026,.018],'gold',8)
        loft([L0+.04,L0+.10,L0+.16,L0+.40],[.012,.050,.046,.001],[.010,.014,.012,.001],'blade');loft([-.86,-.80,-.76],[.004,.020,.018],[.004,.020,.018],'gold',8)
        for z in (-.20,.16): tube([[0.,0.,z+d] for d in np.linspace(0,.03,4)],R0,.020,'gold',up=[1,0,0],k=8)
        tube([[0.,0.,z] for z in np.linspace(-.17,.15,8)],R0,.0195,'leather',up=[1,0,0],k=8)
    if WP=='banner':
        a,b=13,21;G=np.array([[[-.018-.80*u,.050*np.sin(u*7.5)*u**.6+.02*np.sin(v*4),1.17-.62*v-.05*u*(1-v)-(.10*max(0,1-abs(v-.5)*2)*-1 if False else 0)+(.10*(abs(v-.5)*2-1)*0)] for u in np.linspace(0,1,b)] for v in np.linspace(0,1,a)]);plate.out=np.array([.4,2.,.8]);plate(G,lambda i,j:R0,'flag',rim=.006,uv=UVsc(a,b),rims=(1,1,0,1))
        W2_=Image.new('RGB',(768,600),tuple(PAL['cloth']));em=Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'emblem_lion.png'));em=em.resize((270,455),Image.LANCZOS);W2_.paste(em,(249,72),em);W2_.save(OUT+'flag.png')
    if WP=='hammer':
        pole(-.36,.66,.020,'wood');tube([[0.,0.,z] for z in np.linspace(-.30,.14,10)],R0,.0235,'leather',up=[1,0,0],k=8)
        for z in (-.36,.16,.44): loft([z-.02,z,z+.02,z+.04],[.022,.034,.034,.022],[.022,.034,.034,.022],'gold',8,rot=np.pi/8)
        for x0_,x1_,h0,h1 in ((-.155,-.115,.060,.082),(-.115,.115,.074,.074),(.115,.155,.082,.060)):
            V=np.array([[x,sy*h*.82,.60+sz*h] for x,h in ((x0_,h0),(x1_,h1)) for sy,sz in ((-1,-.6),(-1,.6),(-.6,1),(.6,1),(1,.6),(1,-.6),(.6,-1),(-.6,-1))]);F=list(grid(2,8,True))+[[0,i,i+1] for i in range(1,7)]+[[8,8+i,9+i] for i in range(1,7)];F=np.array(F);V2=V[F].reshape(-1,3);F2=np.arange(len(V2)).reshape(-1,3);n=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);c=V2.reshape(-1,3,3).mean(1)-[(x0_+x1_)/2,0,.60];fl=(n*c).sum(1)<0;F2[fl]=F2[fl][:,::-1];n[fl]*=-1;add('gold' if abs(x0_+x1_)>.01 else 'steel',V2,F2,R0,np.zeros((len(V2),2)),np.repeat(nz(n),3,0))
        for sy in (1,-1):
            for i in range(4):
                a=i*np.pi/2;d=np.array([np.cos(a),np.sin(a)]);p=np.array([-d[1],d[0]]);q=[[0,sy*.074,.60],[d[0]*.016+p[0]*.016,sy*.064,.60+d[1]*.016+p[1]*.016],[d[0]*.060,sy*.062,.60+d[1]*.060],[d[0]*.016-p[0]*.016,sy*.064,.60+d[1]*.016-p[1]*.016]]
                for t_ in ((0,1,2),(0,2,3)): v=np.array([q[k] for k in t_]);n=np.cross(v[1]-v[0],v[2]-v[0]);f=[[0,1,2]] if n[1]*sy>0 else [[0,2,1]];add('gold',v,f,R0,np.zeros((3,2)),np.tile(nz(n*np.sign(n[1]*sy)),(3,1)))
    dump(P,OUT+'sword.json')
# ===== 활·화살통 =====
if ON('bow'):   # 원화 한 장에서 활대만 따로 뜨고, 시위는 가는 줄로 새로 단다. 좌표는 바다의 장부 활과 같게(손잡이가 원점, 시위가 몸 쪽 +x)
    import propkit,sheets as sh_;cv=propkit.cv2;c_=RC['parts']['bow'];im_=cv.cvtColor(cv.imread(c_['art']),cv.COLOR_BGR2RGB);Fg,Bg=sh_.split(im_,2,26);x0,y0,x1,y1,m_=Fg[0];wd_=int(np.median([np.ptp(np.where(r)[0])+1 for r in Fg[1][4][y0+20:y1-20] if r.any()]));k_=max(5,int(wd_*.45))|1;lim_=cv.morphologyEx(m_.astype(np.uint8),cv.MORPH_OPEN,cv.getStructuringElement(cv.MORPH_ELLIPSE,(k_,k_)));lim_=cv.dilate(lim_,np.ones((5,5)))>0
    n9,l9,s9,_=cv.connectedComponentsWithStats((lim_&m_).astype(np.uint8));lim_=l9==(1+int(np.argmax(s9[1:,4])));st_=m_&~lim_;sx_=np.median(np.where(st_[y0+(y1-y0)//4:y1-(y1-y0)//4])[1]);im_[m_&~lim_]=np.median(im_[:20,:20].reshape(-1,3),0);cv.imwrite(OUT+'bow_art.png',cv.cvtColor(im_,cv.COLOR_RGB2BGR))
    ys_,xs_=np.where(lim_);by0,by1=ys_.min(),ys_.max();bx0,bx1=xs_.min(),xs_.max();L_=c_.get('length',1.30);V,F,UV,tex=propkit.sheet(OUT+'bow_art.png',L_,420 if LITE else 2600,{'smooth':1.2,'res':700,'edge':1.0,'thick':.9,'round_from':0.,**c_});cv.imwrite(OUT+'bow.png',cv.cvtColor(tex,cv.COLOR_RGB2BGR))
    sc_=L_/(by1-by0+7);cx_=(bx0+bx1)/2;md_=np.where(lim_[(by0+by1)//2-4:(by0+by1)//2+4])[1].mean();gx_=(md_-cx_)*sc_;V=np.asarray(V,float);side_=-1 if sx_<md_ else 1;V=np.stack([(V[:,0]-gx_)*side_,V[:,1],V[:,2]],1);sg_=abs(sx_-md_)*sc_
    gk=(np.abs(V[:,1])<.055);gd=max(np.ptp(V[gk,0]),np.ptp(V[gk,2])) if gk.sum()>5 else .03;print('활: 길이 %.2fm, 시위까지 %.0fmm, 손잡이 %.0fmm'%(L_,sg_*1000,gd*1000))
    V=np.stack([V[:,0],-V[:,2],V[:,1]],1);N=vnorm(V,F);N*=np.sign((N*(V-[0,0,0])*[0,1,0]).sum() or 1);V2=V[F].reshape(-1,3);n=N[F].reshape(-1,3);g_=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);F2=np.arange(len(V2)).reshape(-1,3);fl=(g_*n.reshape(-1,3,3).mean(1)).sum(1)<0;F2[fl]=F2[fl][:,::-1];P={};add('bow',V2,F2,R0,np.stack([UV[:,0],1-UV[:,1]],1)[F].reshape(-1,2),n)
    for L9 in P.values(): L9[:]=[(v,f,n_9,u,[{'hand_l':1.}]*len(v),u2,co) for v,f,n_9,u,w_9,u2,co in L9]
    tip=V[:,2].max()*.965;tube([[sg_,0,z] for z in (-tip,0.,tip)],[{'hand_l':1.},{'bow_str':1.},{'hand_l':1.}],.0024,'leather',up=[1,0,0],k=4)   # 시위 가운데는 따로 움직이는 뼈를 따라 당겨진다
    if RC['parts'].get('quiver',{}).get('arrow'):   # 시위에 거는 화살: 쏠 때만 보인다
        q_=RC['parts']['quiver'];al=c_.get('arrow_length',.50);Va,Fa,Ua,ta_=propkit.sheet(q_['arrow'],al,110 if LITE else 500,{'round_from':0.,'res':500});cv.imwrite(OUT+'arrow.png',cv.cvtColor(ta_,cv.COLOR_RGB2BGR));Va=np.asarray(Va,float);Fa=np.asarray(Fa);Vb=np.stack([sg_-(Va[:,1]+al/2),-Va[:,2],Va[:,0]],1);N=vnorm(Vb,Fa);V2=Vb[Fa].reshape(-1,3);g_=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);k_=np.sign((g_*(V2.reshape(-1,3,3).mean(1)-Vb.mean(0))*[0,1,1]).sum());add('arrow',V2,np.arange(len(V2)).reshape(-1,3),{'bow_arrow':1.},np.stack([Ua[:,0],1-Ua[:,1]],1)[Fa].reshape(-1,2),N[Fa].reshape(-1,3)*(k_ or 1))
    dump(P,OUT+'bow.json');RC['bow_string']=round(float(sg_),4)
if ON('quiver'):   # 화살통은 허리 오른쪽 뒤. 자리는 cast 가 옷 겉면을 재서 정한다. 화살은 깃만 밖으로 나온다
    import propkit;cv=propkit.cv2;c_=RC['parts']['quiver'];P={};V,F,UV,tex=propkit.sheet(c_['art'],c_.get('length',.50),300 if LITE else 1600,{'round_from':0.,**c_});cv.imwrite(OUT+'quiver.png',cv.cvtColor(tex,cv.COLOR_RGB2BGR))
    def put_(k,V,F,UV): V=np.asarray(V,float);V=np.stack([V[:,0],-V[:,2],V[:,1]],1);N=vnorm(V,F);V2=V[F].reshape(-1,3);n=N[F].reshape(-1,3);c9=V2.reshape(-1,3,3).mean(1)-V.mean(0);g_=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);add(k,V2,np.arange(len(V2)).reshape(-1,3),R0,np.stack([UV[:,0],1-UV[:,1]],1)[F].reshape(-1,2),n*(1 if (g_*c9).sum()>0 else -1))
    put_('quiver',V,F,UV);La=c_.get('length',.50);mo=.17*La
    if c_.get('arrow'):
        Va,Fa,Ua,ta_=propkit.sheet(c_['arrow'],c_.get('arrow_length',.66),90 if LITE else 420,{'round_from':0.,'res':500});cv.imwrite(OUT+'arrow.png',cv.cvtColor(ta_,cv.COLOR_RGB2BGR));Va=np.asarray(Va,float);Va=Va*[1,-1,-1]   # 깃이 위로
        for i,(x_,z_,r_,h_) in enumerate(((-.030,.006,.0,.0),(-.012,-.010,.9,.025),(.008,.010,-.5,-.012),(.026,-.006,1.9,.014),(.0,.0,2.6,.034))):
            c,s_=np.cos(r_),np.sin(r_);Vb=np.stack([Va[:,0]*c-Va[:,2]*s_+x_,Va[:,1]+La*.5-.02+h_-.10*La,Va[:,0]*s_+Va[:,2]*c+z_],1);put_('arrow',Vb,np.asarray(Fa),Ua)
    dump(P,OUT+'quiver_raw.json')
if ON('braid'):   # 땋은 머리·리본: 뒤 그림에서 땋은 줄기와 리본만 따고, 두께와 휘어진 길은 옆 그림에서 잰다. 자리는 cast 가 머리 크기에 맞춘다
    import propkit,sheets as sh_;cv=propkit.cv2;c_=RC['parts']['braid'];im_=cv.cvtColor(cv.imread(c_['art']),cv.COLOR_BGR2RGB);Fg,Bg=sh_.split(im_,2,26);S9,B9=Fg[0],Fg[1];lab9=cv.cvtColor(im_,cv.COLOR_RGB2LAB).astype(int);rib=(lab9[...,2]<118)&(B9[4]|S9[4]);yr=np.where((rib&B9[4]).any(1))[0];yt9=int(yr[0]);yb9=int(B9[3]);lo=int(yt9+.45*(yb9-yt9));w9=np.array([np.where(B9[4][y])[0][[0,-1]] for y in range(lo,yb9-4)]);cx9=float(np.median(w9.mean(1)));hw9=np.percentile(np.ptp(w9[:len(w9)//3],axis=1),80)/2;yy,xx=np.mgrid[:im_.shape[0],:im_.shape[1]]
    grow=np.interp(yy,[yt9,lo],[.95,1.08]);mb=B9[4]&(((np.abs(xx-cx9)<hw9*grow)&(yy>=yt9-4))|cv.dilate((rib&B9[4]).astype(np.uint8),np.ones((5,5))).astype(bool));ls9=np.array([np.where(S9[4][y])[0][[0,-1]] if S9[4][y].any() else (0,0) for y in range(im_.shape[0])],float);tw=np.array([ls9[y,1]-ls9[y,0] for y in range(lo,yb9-4) if S9[4][y].any()]);dw=np.percentile(tw[:max(4,len(tw)//3)],50);ms=S9[4]&(yy>=yt9-4)&(xx-ls9[:,:1]<dw*1.05)
    bgc=np.median(im_[:20,:20].reshape(-1,3),0);o9=np.full((im_.shape[0],im_.shape[1],3),bgc,np.uint8);x0=int(cx9-hw9*3);o9[mb]=im_[mb];sh9=int(S9[0]);q=np.full_like(o9,bgc.astype(np.uint8));q[ms]=im_[ms];qx=np.where(ms.any(0))[0];bw=np.where(mb.any(0))[0];cv9=np.full((o9.shape[0],(bw[-1]-bw[0])+(qx[-1]-qx[0])+120,3),bgc.astype(np.uint8),np.uint8);cv9[:,30:30+bw[-1]-bw[0]+1]=o9[:,bw[0]:bw[-1]+1];cv9[:,90+bw[-1]-bw[0]:91+bw[-1]-bw[0]+qx[-1]-qx[0]]=q[:,qx[0]:qx[-1]+1];cv.imwrite(OUT+'braid_art.png',cv.cvtColor(cv9,cv.COLOR_RGB2BGR))
    my=np.where(mb.any(1))[0];Lp=my[-1]-my[0]+7;V,F,UV,tex=propkit.sheet(OUT+'braid_art.png',Lp/1000,500 if LITE else 5200,{'round_from':0.,'bevel':.9,'smooth':1.4,'res':560,**c_});t9=tex.astype(int);gy=cv.dilate(((np.ptp(t9,axis=2)<22)&(t9.mean(2)>95)&(t9.mean(2)<190)).astype(np.uint8),np.ones((5,5)))>0;from scipy.ndimage import distance_transform_edt as ed_;ii=ed_(gy,return_distances=False,return_indices=True);tex=tex[ii[0],ii[1]]   # 가닥 사이로 비친 배경 회색은 옆 머리색으로
    cv.imwrite(OUT+'braid.png',cv.cvtColor(tex,cv.COLOR_RGB2BGR));V=np.asarray(V,float);yc=(my[0]+my[-1])/2;py_=yc-V[:,1]*1000;xm=(bw[0]+bw[-1])/2;path=gaussian_filter1d(ls9[:,0],14)+dw/2;sx9=np.interp(py_,np.arange(len(path)),path)
    Vp=np.stack([(xm+V[:,0]*1000-(B9[0]+B9[2])/2),py_,sx9-V[:,2]*1000],1);P={};N=vnorm(V,F);V2=V[F].reshape(-1,3);g_=np.cross(V2[1::3]-V2[::3],V2[2::3]-V2[::3]);k_=np.sign((g_*N[F].mean(1)).sum());add('braid',Vp[F].reshape(-1,3),np.arange(3*len(F)).reshape(-1,3),R0,np.stack([UV[:,0],1-UV[:,1]],1)[F].reshape(-1,2),N[F].reshape(-1,3)*k_);dump(P,OUT+'braid_raw.json')
    RC['braid_px']=dict(top=int(min(B9[1],S9[1])),front=int(S9[2]),width=int(B9[2]-B9[0]),y0=int(my[0]),y1=int(my[-1]));print('땋은 머리: %d점, 줄기 폭 %d 두께 %d'%(len(V),hw9*2,dw))
# ===== 가슴판 그림 =====
w2,h2=2048,2480;im=Image.new('RGB',(w2,h2),tuple(PAL['steel_ramp'][2]));D=ImageDraw.Draw(im)
X=lambda x,b:((x+.24)/.48*.5 if not b else 1-(x+.24)/.48*.5)*w2
Y=lambda z:(1.56-z)/.58*h2
for b in (False,True):
    for zz in (1.20,1.135,1.075):
        for o,c,t in ((.004,(74,64,76),16),(-.004,(176,166,184),9)): D.line([(X(-.24,b),Y(zz+.02+o)),(X(0,b),Y(zz-.012+o)),(X(.24,b),Y(zz+.02+o))],fill=c,width=t)
    D.line([(X(0,b),Y(1.25)),(X(0,b),Y(1.0))],fill=(196,188,204),width=12)
blu=[(-.150,1.56),(.150,1.56),(.150,1.34),(.122,1.245),(.092,1.19),(.092,1.12),(0,1.165),(-.092,1.12),(-.092,1.19),(-.122,1.245),(-.150,1.34)]
if not PARAM('cuirass','steel',False): D.polygon([(X(x,False),Y(z)) for x,z in blu],fill=tuple(PAL['cloth']))
bk=[] if PARAM('cuirass','steel',False) else [(-.165,1.56),(.165,1.56),(.165,1.40),(0,1.25),(-.165,1.40)];bk and D.polygon([(X(x,True),Y(z)) for x,z in bk],fill=tuple(PAL['cloth']));q=[(X(x,True),Y(z)) for x,z in bk]
for t,c in () if not bk else ((64,(96,54,18)),(48,tuple(PAL['gold_ramp'][2])),(14,(250,196,96))): D.line(q[2:5],fill=c,width=t,joint='curve')
if PARAM('cuirass','tunic',False):
    im.paste(tuple(PAL['cloth']),(0,0,w2,h2))
    for b in (False,True):
        for x_ in (-.155,.155): D.line([(X(x_,b),Y(1.5)),(X(x_,b),Y(1.0))],fill=tuple(PAL['gold_ramp'][2]),width=20)
im=im.filter(ImageFilter.GaussianBlur(3))
if PARAM('cuirass','emblem',None):
    em=Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'emblem_%s.png'%PARAM('cuirass','emblem',None)));z1,z0=1.425,1.205;hh_=int(Y(z0)-Y(z1));ww_=int((X(.07,False)-X(-.07,False)));em=em.resize((ww_,hh_),Image.LANCZOS);im.paste(em,(int(X(0,False)-ww_/2),int(Y(z1))),em)
a=np.asarray(im).astype(float);rg=np.random.default_rng(2);nn=gaussian_filter1d(gaussian_filter1d(rg.normal(size=(h2//4,w2//4)),14,axis=0),5,axis=1);nn=nn/nn.std();nn=np.asarray(Image.fromarray(nn.astype(np.float32)).resize((w2,h2),Image.BICUBIC))
zg=np.linspace(1.08,.86,h2)[:,None];Image.fromarray(np.clip(a*(zg*(1+.045*nn))[...,None],0,255).astype(np.uint8)).resize((1024,1240),Image.LANCZOS).save(OUT+'cuirass.png')
# ===== 금속 느낌 그림(원화 색) =====
def cap(st,hl,fn,streak):
    y,x=np.mgrid[:256,:256]/127.5-1;ny=-y;r=np.hypot(x,y);t=np.clip((ny*.80-x*.45+1)/2,0,1);k=np.linspace(0,1,len(st));o=np.stack([np.interp(t,k,[c[i] for c in st]) for i in range(3)],-1)
    for cx,cy,sx_,sy_,am in streak: u=(x-cx)*.87+(y-cy)*.5;v=-(x-cx)*.5+(y-cy)*.87;g=np.exp(-(u/sx_)**2-(v/sy_)**2)*am;o=o*(1-g[...,None])+np.array(hl)*g[...,None]
    o*=(1-.30*np.clip((r-.78)/.22,0,1))[...,None];Image.fromarray(np.clip(o,0,255).astype(np.uint8)).save(fn)
cap([tuple(c) for c in PAL['steel_ramp']],tuple(PAL['steel_hi']),OUT+'m_steel.png',[(-.35,-.42,.34,.10,.85),(.45,.35,.30,.06,.28)])
cap([tuple(c) for c in PAL['gold_ramp']],tuple(PAL['gold_hi']),OUT+'m_gold.png',[(-.35,-.42,.30,.11,.9),(.45,.38,.28,.06,.35)])
cap([(150,)*3,(190,)*3,(222,)*3,(240,)*3,(252,)*3],(255,255,255),OUT+'m_soft.png',[])
rg=np.random.default_rng(4);a=gaussian_filter1d(gaussian_filter1d(rg.normal(size=(512,512)),9,axis=0,mode='wrap'),2,axis=1,mode='wrap');b=gaussian_filter1d(gaussian_filter1d(rg.normal(size=(512,512)),18,axis=1,mode='wrap'),18,axis=0,mode='wrap');Image.fromarray(np.clip(128+a/a.std()*16+b/b.std()*20,0,255).astype(np.uint8)).save(OUT+'brush.png')

json.dump({'pal':PAL,'rc':RC},open(OUT+'info.json','w'),ensure_ascii=False)
print(RC['name'],'가벼운 모델' if LITE else '자세한 모델',sum(TOT),'면')

import shutil;shutil.copy(os.path.join(os.path.dirname(os.path.abspath(__file__)),'steel_detail.png'),OUT+'detail.png')

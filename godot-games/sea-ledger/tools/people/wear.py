"""옷·모자·장신구를 몸 치수에 맞춰 코드로 만든다. 단위 dm. 전부 가까운 몸 세모에 묶여 체형·얼굴 조절을 따라간다."""
from make import *
def sm(a,k):   # 고리 모양 매끈하게
    w=np.exp(-0.5*(np.arange(-3*k,3*k+1)/k)**2); w/=w.sum(); n=len(a); return np.array([(a[(i+np.arange(-3*k,3*k+1))%n]*w).sum() for i in range(n)])
class Hull:
    """점 무리를 높이마다 잘라 둘레 반지름을 잰다"""
    def __init__(s,P,n=72): s.P=P; s.n=n; s.th=np.linspace(0,2*np.pi,n,endpoint=False)
    def c(s,y,h=.35):
        q=s.P[np.abs(s.P[:,1]-y)<h]; return np.array([(q[:,0].max()+q[:,0].min())/2,(q[:,2].max()+q[:,2].min())/2]),q
    def ring(s,y,mg,h=.35,k=3,c=None):
        cc,q=s.c(y,h); c=cc if c is None else c; d=q[:,[0,2]]-c; a=np.arctan2(d[:,0],d[:,1]); r=np.hypot(d[:,0],d[:,1]); o=np.zeros(s.n)
        U=np.stack([np.sin(s.th),np.cos(s.th)],1); sup=(d@U.T).max(0)   # 볼록 껍질
        o=np.min([sup[j]/np.maximum(1e-3,np.cos((s.th-s.th[j]+np.pi)%(2*np.pi)-np.pi)) if True else 0 for j in range(s.n)]+[np.full(s.n,99.)],0,where=np.array([[np.cos((x-s.th[j]+np.pi)%(2*np.pi)-np.pi)>.15 for x in s.th] for j in range(s.n)]+[[True]*s.n]),initial=99.)
        return sm(o,k)+mg,c
def tube(rows,close=True,uvs=(1.,1.)):
    """rows: [R][N][3] → 점, uv, 면"""
    R=np.array(rows); r,n,_=R.shape; P=R.reshape(-1,3); L=np.zeros((r,n+1)); H=np.zeros((r,n))
    for i in range(r): L[i,1:]=np.cumsum(np.linalg.norm(np.roll(R[i],-1,0)-R[i],axis=1))
    L/=np.maximum(L[:,-1:],1e-6); per=np.linalg.norm(np.roll(R[r//2],-1,0)-R[r//2],axis=1).sum(); vv=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(R,axis=0),axis=2).mean(1))])
    uv=np.array([[L[i,j]*per*uvs[0],vv[i]*uvs[1]] for i in range(r) for j in range(n+1)]); F=[]
    for i in range(r-1):
        for j in range(n if close else n-1):
            k=(j+1)%n; F.append([(i*n+j,i*(n+1)+j),((i+1)*n+j,(i+1)*(n+1)+j),((i+1)*n+k,(i+1)*(n+1)+j+1),(i*n+k,i*(n+1)+j+1)])
    return P,uv,F
def join(*g):
    P=[];U=[];F=[];a=b=0
    for p,u,f in g: P.append(p);U.append(u);F+= [[(x+a,y+b) for x,y in q] for q in f]; a+=len(p); b+=len(u)
    return np.concatenate(P),np.concatenate(U),F
def sweep(path,rx,rz=None,n=8,closed=False,taper=None):
    """길을 따라가는 둥근 끈"""
    p=np.array(path); m=len(p); rz=rz or rx; t=np.gradient(p,axis=0) if not closed else np.roll(p,-1,0)-np.roll(p,1,0); t=nrm(t); up=np.array([0,1.,0]); rows=[]
    for i in range(m):
        s=np.cross(t[i],up); s=nrm(s) if np.linalg.norm(s)>1e-3 else np.array([1.,0,0]); u=np.cross(s,t[i]); k=1 if taper is None else taper[i]
        rows.append([p[i]+k*(s*rx*np.cos(a)+u*rz*np.sin(a)) for a in np.linspace(0,2*np.pi,n,endpoint=False)])
    if closed: rows.append(rows[0])
    return tube(rows)
def ell(c,r,n=10,m=7,rot=None):
    rows=[[np.array([np.sin(a)*np.sin(b),np.cos(b),np.cos(a)*np.sin(b)])*r for a in np.linspace(0,2*np.pi,n,endpoint=False)] for b in np.linspace(.001,np.pi-.001,m)]; P,u,f=tube(rows); P=P if rot is None else P@rot.T
    return P+c,u,f
def rbox(c,r,p=4.0,n=20,m=10):
    """모서리 둥근 상자"""
    P,u,f=ell(np.zeros(3),np.ones(3),n,m); k=(np.abs(P)**p).sum(1)**(-1/p); return P*k[:,None]*r+c,u,f
class Wear:
    def __init__(s,m,TP,PP,hem):
        s.m=m; s.armT=[JI[x] for x in JI if any(k in x for k in('upperarm','lowerarm','hand'))]; s.hem=hem
        s.T=TP; s.body=m.V[BVI]; hw=W[BVI][:,[JI['head']]].sum(1); s.head=s.body[hw>.6]; s.neck=m.V[list(JV['joint-neck'])].mean(0) if 'joint-neck' in JV else None
        top=m.parts[[p['name'] for p in m.parts].index('doublet')]['clo']; Wt=(W[top.b]*np.maximum(top.w,0)[:,:,None]).sum(1); s.tw=Wt; s.trunk=Hull(np.concatenate([TP[Wt[:,s.armT].sum(1)<.12],PP]))
        s.pel=[JI['pelvis'],JI['thigh_l'],JI['thigh_r'],JI['spine_01']]
    def skw(s,P,y0,y1):   # 치맛자락 무게: 골반 + 좌우 허벅지를 부드럽게
        w=np.zeros((len(P),len(NAMES))); t=np.clip((y0-P[:,1])/(y0-y1),0,1); lr=1/(1+np.exp(-P[:,0]*3.2)); th=.90*np.clip(t*1.25,0,1)**.7
        w[:,JI['thigh_l']]=th*lr; w[:,JI['thigh_r']]=th*(1-lr); w[:,JI['pelvis']]=(1-th)*np.clip(.4+t*2,0,1); w[:,JI['spine_01']]=(1-th)*(1-np.clip(.4+t*2,0,1)); return w
    def skirt(s,name,y0,y1,mg,flare,gap,pl,amp,n=108,rows=12,back=0.0):
        H=Hull(s.trunk.P,n); R=[];last=None; c0=H.c(y0)[0]
        for i in range(rows):
            t=i/(rows-1); y=y0+(y1-y0)*t; r,c=H.ring(max(y,s.trunk.P[:,1].min()+.4),mg,c=c0); r=r+flare*t**1.1
            if last is not None: r=np.maximum(r,last)
            last=r.copy(); w=amp*t**.7*(np.cos(H.th*pl)*.6+np.cos(H.th*pl*.5+1.1)*.4); a=H.th.copy()
            if gap: g=gap*(.35+.65*t); a=g+H.th*(2*np.pi-2*g)/(2*np.pi)*n/(n-1)
            rr=np.interp(a,np.append(H.th,2*np.pi),np.append(r+w,(r+w)[0])); R.append(np.stack([c0[0]+np.sin(a)*rr,np.full(n,y)-.05*np.cos(a*pl)*t,c0[1]+np.cos(a)*rr-back*t*np.maximum(0,-np.cos(a))],1))
        P,u,F=tube(R,close=not gap,uvs=(.5,.5)); return s.piece(name,(P,u,F),s.skw(P,y0,y1))
    def piece(s,name,g,wt=None):
        P,u,F=g; return s.m.add(name,P,u,F,wt=wt)
    def body_w(s,P):
        b,w=s.m.bind(P); return (W[b]*w[:,:,None]).sum(1)
    def vest(s,mg,y0,sleeve=.5,neck=0.0,vneck=0.0):
        c=[p for p in s.m.parts if p['name']=='doublet'][0]['clo']; N=vnormals(s.T,tris([[a for a,_ in q] for q in c.f])); P=s.T+N*mg; ny=s.T[:,1].max(); F=[]
        for q in c.f:
            v=[a for a,_ in q]; p=s.T[v].mean(0)
            if s.tw[v][:,s.armT].sum(1).mean()>sleeve or p[1]<y0 or p[1]>ny-neck: continue
            if vneck and p[2]>0 and p[1]>ny-vneck and abs(p[0])<(p[1]-(ny-vneck))*.55: continue
            F.append(q)
        F=s.smooth_edge(P,F,y0); return P,c.vt*8,F
    def smooth_edge(s,P,F,y0):
        """가장자리 들쭉날쭉한 것 펴기"""
        e={}
        for q in F:
            v=[a for a,_ in q]
            for i in range(len(v)): k=tuple(sorted((v[i],v[(i+1)%len(v)]))); e[k]=e.get(k,0)+1
        nb={}
        for (a,b),n in e.items():
            if n==1: nb.setdefault(a,[]).append(b); nb.setdefault(b,[]).append(a)
        for _ in range(10):
            Q=P.copy()
            for a,l in nb.items():
                if len(l)==2: Q[a]=P[a]*.5+P[l].mean(0)*.5
            P[:]=Q
        s.edge=nb; return F
    def rim(s,P,r=.07):
        """가장자리에 두른 가두리 끈"""
        seen=set(); out=[]
        for a in s.edge:
            if a in seen: continue
            l=[a];seen.add(a);cur=a
            while True:
                nx=[b for b in s.edge[cur] if b not in seen]
                if not nx: break
                cur=nx[0];seen.add(cur);l.append(cur)
            if len(l)>8: out.append(sweep(P[l],r,n=6,closed=True))
        return join(*out)
    def belt(s,y,h,mg,n=72):
        r,c=s.trunk.ring(y,mg,h=.4); th=s.trunk.th; R=[]
        for dy,dr in ((-h,-.10),(-h,.0),(-h*.5,.05),(h*.5,.05),(h,.0),(h,-.10)): R.append(np.stack([c[0]+np.sin(th)*(r+dr),y+dy+.10*np.cos(th)*0,c[1]+np.cos(th)*(r+dr)],1) if False else np.stack([c[0]+np.sin(th)*(r+dr),np.full(n,y+dy),c[1]+np.cos(th)*(r+dr)],1))
        s.bc=c; s.br=r; return tube(R)
    def at(s,deg,out=0.0): 
        i=int(round((deg%360)/360*72))%72; a=np.radians(deg); return np.array([s.bc[0]+np.sin(a)*(s.br[i]+out),0,s.bc[1]+np.cos(a)*(s.br[i]+out)]),a
    def disc_line(s,y0,y1,n,r,mg,H):   # 앞섶 단추
        g=[]
        for i in range(n):
            y=y0+(y1-y0)*i/(n-1); q=H[(np.abs(H[:,0])<.35)&(np.abs(H[:,1]-y)<.3)]; z=q[:,2].max()+mg; g.append(ell(np.array([0,y,z]),np.array([r,r,r*.55]),10,6))
        return join(*g)
def headring(m,w,y,tilt,mg,n=72,k=2):
    """이마에서 뒤통수로 기운 평면에서 머리 둘레"""
    P=w.head; c=np.array([0,(P[:,2].max()+P[:,2].min())/2]); yy=P[:,1]-(P[:,2]-c[1])*tilt; q=P[np.abs(yy-y)<.22]; H=Hull(np.stack([q[:,0],np.zeros(len(q)),q[:,2]],1),n); r,_=H.ring(0,mg,h=9,k=k,c=c); th=H.th
    return th,r,c
def headpt(th,r,c,y,tilt): x=np.sin(th)*r; z=np.cos(th)*r; return np.stack([c[0]+x,y+z*tilt,c[1]+z],1)

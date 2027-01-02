# 머리 굽기: 완성된 확대용 머리(얼굴·머리카락·눈썹)를 적은 면으로 줄이고, 색은 그림 한 장에 다시 구워 넣는다.
# 가벼운 모델이 얼굴을 따로 계산하지 않으므로 확대용과 모양·색이 같고, 앞/옆 그림 이음선이 생기지 않는다.
import json,sys,numpy as np,cv2
from scipy.spatial import cKDTree
import fast_simplification as fs
nz=lambda a:a/(np.linalg.norm(a,axis=-1,keepdims=True)+1e-12)
def part(o,m):
    q=o[m];r=lambda k,n:np.array(q[k],float).reshape(-1,n);return dict(v=r('v',3),n=nz(r('n',3)),u=r('u',2),u2=r('u2',2),c=r('c',3),F=np.array(q['i'],int).reshape(-1,3),b=np.array(q['b']).reshape(-1,4),w=r('w',4))
def simp(P,n,agg=8):
    _,ix,iv=np.unique(P['v'].round(4),axis=0,return_index=True,return_inverse=True);iv=iv.ravel();F=iv[P['F']];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])];V=P['v'][ix]
    if len(F)<=n: return V,F
    v,f=fs.simplify((V*1000).astype(np.float32),F.astype(np.int32),target_count=n,agg=agg);return v.astype(float)/1000,np.asarray(f).astype(int)
def thin(P,n,keep=None):   # keep: 점마다 0~1, 1에 가까울수록 면을 많이 남긴다
    import bpy
    _,ix,iv=np.unique(P['v'].round(4),axis=0,return_index=True,return_inverse=True);iv=iv.ravel();F=iv[P['F']];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])];F=F[np.unique(np.sort(F,1),axis=0,return_index=True)[1]];V=P['v'][ix]
    if len(F)<=n: return V,F
    me=bpy.data.meshes.new('t');me.from_pydata((V*10).tolist(),[],F.tolist());ob=bpy.data.objects.new('t',me);bpy.context.scene.collection.objects.link(ob);md=ob.modifiers.new('d','DECIMATE')
    if keep is not None:
        g=ob.vertex_groups.new(name='k');kv=keep(V)
        for t in range(10): q=np.where((kv*9.99).astype(int)==t)[0]; len(q) and g.add(q.tolist(),.05+.1*t,'REPLACE')
        md.vertex_group='k';md.invert_vertex_group=True;md.vertex_group_factor=1.
    md.ratio=n/len(F);md.use_collapse_triangulate=True;e=ob.evaluated_get(bpy.context.evaluated_depsgraph_get());m=e.to_mesh();v=np.zeros(len(m.vertices)*3);m.vertices.foreach_get('co',v);f=np.array([list(q.vertices)[:3] for q in m.polygons],int);e.to_mesh_clear();bpy.data.objects.remove(ob);bpy.data.meshes.remove(me);v=v.reshape(-1,3)/10
    if len(f)==0: return simp(P,n)
    ar=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1);f=f[ar>1e-9];u,iv=np.unique(f,return_inverse=True);return v[u],iv.reshape(-1,3)
def unwrap(V,F,size,hig=None):   # 여섯 방향으로 나눠 평평하게 펴고, 조각을 줄 맞춰 담는다
    from scipy.sparse import coo_matrix;from scipy.sparse.csgraph import connected_components as cc
    hig=hig or size
    n=nz(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]));o=V.mean(0)
    if (n*(V[F].mean(1)-o)).sum(1).mean()<0: n=-n
    A=np.array([[0,0,1.],[0,0,-1],[1,0,0],[-1,0,0],[0,1,0],[0,-1,0]]);bias=np.array([.16,.04,0,0,0,0]);E={}
    for t,f in enumerate(F):
        for a,b in((0,1),(1,2),(2,0)): E.setdefault((min(f[a],f[b]),max(f[a],f[b])),[]).append(t)
    pr=np.array([x for x in E.values() if len(x)==2]);sc=n@A.T+bias;base=sc.copy()
    for _ in range(12): z=np.zeros_like(sc);np.add.at(z,pr[:,0],sc[pr[:,1]]);np.add.at(z,pr[:,1],sc[pr[:,0]]);c=np.bincount(pr.ravel(),minlength=len(F))[:,None];sc=base*.5+.5*z/np.maximum(c,1)
    sc=np.where(n@A.T>.17,sc,-9);lb=sc.argmax(1)
    def isl(lb): k=lb[pr[:,0]]==lb[pr[:,1]];return cc(coo_matrix((np.ones(k.sum()),(pr[k,0],pr[k,1])),shape=(len(F),)*2),False)
    for _ in range(4):   # 아주 작은 조각은 이웃 조각에 붙인다
        k_,l=isl(lb);cnt=np.bincount(l)
        for a,b in np.r_[pr,pr[:,::-1]]:
            if cnt[l[a]]<8 and cnt[l[b]]>cnt[l[a]] and n[a]@A[lb[b]]>.10: lb[a]=lb[b]
    k_,l=isl(lb);X={0:(0,1,1),1:(0,1,-1),2:(2,1,-1),3:(2,1,1),4:(0,2,1),5:(0,2,-1)};uv=np.zeros((len(F),3,2))
    for d,(a,b,sg) in X.items(): m=lb==d;uv[m]=np.stack([V[F[m]][:,:,a]*sg,-V[F[m]][:,:,b]],-1)
    lo=np.array([uv[l==i].min((0,1)) for i in range(k_)]);hi=np.array([uv[l==i].max((0,1)) for i in range(k_)]);wh=hi-lo;od=np.argsort(-wh[:,1])
    def pack(z,place=False):   # 줄마다 높이를 맞추고, 남는 자리에 작은 조각을 끼운다
        pad=2;S_=np.ceil(wh*z)+2*pad+1;sky=np.zeros(size);pos=np.zeros((k_,2))
        for i in od:
            w,h=S_[i].astype(int)
            if w>size: return None
            from scipy.ndimage import maximum_filter1d as mf
            top=np.array([0]) if w==size else None;c=np.lib.stride_tricks.sliding_window_view(sky,w).max(1);x=int(c.argmin());y=c[x]
            if y+h>hig: return None
            sky[x:x+w]=y+h;pos[i]=(x+pad+.5,y+pad+.5)
        return pos
    a,b=10.,20000.
    for _ in range(26):
        m=(a*b)**.5
        if pack(m) is None: b=m
        else: a=m
    pos=pack(a);uv=((uv-lo[l][:,None])*a+pos[l][:,None])/[size,hig];print('  조각 %d개, 1mm당 %.2f점'%(k_,a/1000));return F,uv
def near(H,Q,N,k=10):   # 확대용 면 위의 가장 가까운 자리: 면 번호와 무게중심 좌표
    T=H['v'][H['F']];tr=cKDTree(T.mean(1));fn=nz(H['n'][H['F']].mean(1));I=np.zeros(len(Q),int);BC=np.zeros((len(Q),3));DD=np.zeros(len(Q))
    for s in range(0,len(Q),60000):
        q=Q[s:s+60000];i=tr.query(q,k=k)[1];a,b,c=T[i,0],T[i,1],T[i,2];e0,e1,d=b-a,c-a,q[:,None]-a;A=(e0*e0).sum(-1);B=(e0*e1).sum(-1);C=(e1*e1).sum(-1);D=(d*e0).sum(-1);E=(d*e1).sum(-1);de=A*C-B*B+1e-18;x=((C*D-B*E)/de).clip(0,1);y=((A*E-B*D)/de).clip(0,1);t=np.maximum(x+y,1);x/=t;y/=t
        p=a+e0*x[...,None]+e1*y[...,None];dd=np.linalg.norm(p-q[:,None],axis=-1)+.006*((fn[i]*N[s:s+60000][:,None]).sum(-1)<.1);j=dd.argmin(1);r=np.arange(len(q));I[s:s+60000]=i[r,j];x,y=x[r,j],y[r,j];BC[s:s+60000]=np.stack([1-x-y,x,y],1);DD[s:s+60000]=dd[r,j]
    return I,BC,DD
mixa=lambda H,a,I,BC:(H[a][H['F'][I]]*BC[...,None]).sum(1)
def tex(im,u): h,w=im.shape[:2];return cv2.remap(im,(u[:,0]*w-.5).astype(np.float32).reshape(-1,1).clip(0,w-1),(u[:,1]*h-.5).astype(np.float32).reshape(-1,1).clip(0,h-1),cv2.INTER_LINEAR).reshape(len(u),-1) if len(u)<32000 else np.concatenate([tex(im,u[s:s+30000]) for s in range(0,len(u),30000)])
def raster(uv,V,N,F,size,hig=None):   # 그림 칸의 점마다 모델 위 자리
    hig=hig or size;P=np.zeros((hig,size,3));Nn=np.zeros((hig,size,3));ok=np.zeros((hig,size),bool);px=uv*[size,hig]-.5
    for t in range(len(F)):
        a,b,c=px[t];x0,y0=np.maximum(np.floor(px[t].min(0)).astype(int)-1,0);x1,y1=np.minimum(np.ceil(px[t].max(0)).astype(int)+1,[size-1,hig-1]);de=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(de)<1e-9 or x1<x0 or y1<y0: continue
        X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1));s=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/de;r=((b[0]-a[0])*(Y-a[1])-(X-a[0])*(b[1]-a[1]))/de;g=.75/np.sqrt(abs(de));m=(s>=-g)&(r>=-g)&(s+r<=1+g);hard=(s>=0)&(r>=0)&(s+r<=1);m&=hard|~ok[Y,X]
        if not m.any(): continue
        s,r=s[m][:,None],r[m][:,None];k=F[t];P[Y[m],X[m]]=V[k[0]]*(1-s-r)+V[k[1]]*s+V[k[2]]*r;Nn[Y[m],X[m]]=N[k[0]]*(1-s-r)+N[k[1]]*s+N[k[2]]*r;ok[Y[m],X[m]]=True
    return P,nz(Nn),ok
def fill(im,ok):   # 조각 바깥은 가장 가까운 색으로 채운다(멀리서 볼 때 번지지 않게)
    from scipy.ndimage import distance_transform_edt as E
    i=E(~ok,return_distances=False,return_indices=True);return im[i[0],i[1]]
def vnorm(V,F): n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);a=np.zeros_like(V);[np.add.at(a,F[:,j],n) for j in range(3)];return nz(a)
def head(ID,faces=dict(face=3000,hair=3000,eye=480)):
    D='sl/taw/%s/'%ID;o=json.load(open(D+'armor.json'));rd=lambda f:cv2.cvtColor(cv2.imread(D+f,-1),cv2.COLOR_BGR2RGBA if cv2.imread(D+f,-1).shape[2]==3 else cv2.COLOR_BGRA2RGBA).astype(np.float32);out=[];cells=[]
    Hf=part(o,'face');eyey=part(o,'eye')['v'][:,1].mean();Hb=part(o,'brow') if 'brow' in o else None;Tf=rd('face.png')
    v_=Hf['v'];sx=np.sign(v_[:,0]);ax=np.abs(v_[:,0]);eb=(ax>ax[v_[:,1]>eyey-.07].max()-.05)&(v_[:,1]<eyey+.03)&(v_[:,1]>eyey-.10)&(Hf['n'][:,0]*sx<-.15)   # 귀 뒷면: 앞쪽(볼에 붙는 곳)은 볼 속으로 밀어 넣는다 → 면을 줄여도 귓불 앞으로 회색 쐐기가 삐져나오지 않는다
    if eb.sum()>20:
        z0,z1=np.percentile(v_[eb,2],[2,98]);k_=np.clip((v_[:,2]-(z0+.35*(z1-z0)))/(.4*(z1-z0)),0,1)*eb;Hf['v']=v_-np.stack([sx*.007*k_,0*k_,.004*k_],1)
        from scipy.sparse import coo_matrix;from scipy.sparse.csgraph import connected_components as cc   # 귀 앞 가장자리는 볼에 살짝 묻는다(떠 있으면 비스듬히 볼 때 실금)
        _,iv=np.unique(v_.round(4),axis=0,return_inverse=True);iv=iv.ravel();F_=iv[Hf['F']];nu=iv.max()+1;lb=cc(coo_matrix((np.ones(len(F_)*2),(np.r_[F_[:,0],F_[:,1]],np.r_[F_[:,1],F_[:,2]])),shape=(nu,nu)),False)[1][iv];em=np.zeros(len(v_),bool)
        for l in np.unique(lb[eb]):
            q=lb==l
            if q.sum()<len(v_)*.25 and ax[q].min()>.045: em|=q
        for s_ in(-1,1):
            q=np.where(em&(sx==s_))[0]
            if len(q)<30: continue
            yb=((v_[q,1]-v_[q,1].min())/.003).astype(int);zm=np.full(yb.max()+1,-9.);np.maximum.at(zm,yb,v_[q,2]);w_=np.clip(1-(zm[yb]-v_[q,2])/.009,0,1);Hf['v'][q,0]-=s_*.0062*w_
        print('  귀 조각 %d점'%em.sum())
        print('  귀 뒷면 밀어 넣음 %d점 앞뒤 %.0f~%.0fmm'%((k_>0).sum(),z0*1000,z1*1000))
    def one(H,n,size,kind,side=None):
        V,F=thin(H,n,(lambda V:np.maximum(.55*(np.abs(V[:,0])>np.abs(H['v'][:,0]).max()-.045),np.clip(1.25-np.hypot(V[:,0]/.075,np.minimum(np.abs(V[:,1]-eyey+.012)/.045,np.abs(V[:,1]-eyey+.085)/.060)),0,1)*(V[:,2]>H['v'][:,2].max()-.10))) if kind=='face' else None) if side is None else side;N=vnorm(V,F);
        if (N*H['n'][cKDTree(H['v']).query(V)[1]]).sum(1).mean()<0: N=-N
        G,uv=unwrap(V,F,size);P,Nn,ok=raster(uv,V,N,G,size);Q=P[ok];NQ=Nn[ok];I,BC,_=near(H,Q,NQ);c=mixa(H,'c',I,BC);im=np.zeros((size,size,4),np.float32)
        if kind=='face':
            t=np.clip((c[:,:1]-.1)/.8,0,1);t=t*t*(3-2*t);q=tex(Tf,mixa(H,'u2',I,BC))*(1-t)+tex(Tf,mixa(H,'u',I,BC))*t;q[:,3]=255;q[:,:3]*=np.clip(c[:,1:2],0,1.1)
            if Hb is not None:   # 눈썹은 얼굴 그림에 함께 굽는다
                Jb,Bb,_=near(Hb,Q,NQ);pb=(Hb['v'][Hb['F'][Jb]]*Bb[...,None]).sum(1)-Q;z=(pb*NQ).sum(1);la=np.linalg.norm(pb-z[:,None]*NQ,axis=1);k=(np.clip(1-(la-.0004)/.0008,0,1)*((z>-.004)&(z<.008)))[:,None];bc=tex(rd('brow.png'),mixa(Hb,'u',Jb,Bb));q[:,:3]=q[:,:3]*(1-k)+bc[:,:3]*np.clip(mixa(Hb,'c',Jb,Bb)[:,1:2],0,1.1)*k
            g_=(np.ptp(q[:,:3],axis=1)<34)&(q[:,:3].mean(1)>85)&(q[:,:3].mean(1)<200)&(Q[:,1]<eyey-.022)&(Q[:,1]>eyey-.20);mo=g_&(np.abs(Q[:,0])<.055)&(Q[:,1]>eyey-.13)&(Q[:,2]>H['v'][:,2].max()-.09)   # 원화 배경색(회색)이 찍힌 점은 모두 옆의 살·입술색으로(짙은 색으로 메우면 입꼬리에 검은 줄이 생긴다)
            bad=np.zeros_like(ok);bad[ok]=g_;print('  배경색 찍힌 점 %d (입 %d)'%(g_.sum(),mo.sum()))
        else: q=tex(rd('hair.png'),mixa(H,'u',I,BC));q[:,:3]*=np.clip(c[:,1:2],0,1.1)
        im[ok]=q;im=fill(im,ok&~bad if kind=='face' else ok).clip(0,255);tr=cKDTree(H['v']);d,j=tr.query(V,k=6);gd=(H['n'][j]*N[:,None]).sum(-1)>.2;wt=(gd+1e-6)/(d+3e-4);nn=nz((H['n'][j]*wt[...,None]).sum(1))
        if kind=='face':   # 입술이 맞닿는 골은 점 방향이 안쪽을 봐서 회색 줄로 보인다: 입 둘레만 넓게 고른 방향을 쓴다
            dj,jj=tr.query(V,k=400);sm=nz((H['n'][jj]*((H['n'][jj][...,2]>.1)*np.exp(-(dj/.012)**2)+1e-9)[...,None]).sum(1));zf=H['v'][:,2].max();km=(np.clip((.080-np.abs(V[:,0]))/.014,0,1)*np.clip((.046-np.abs(V[:,1]-eyey+.098))/.016,0,1)*(V[:,2]>zf-.09))[:,None]*.85;nn=nz(nn*(1-km)+sm*km)
        if kind=='face':   # 골짜기 면의 앞뒤: 점 방향과 거의 직각이면 어느 쪽이 겉인지 모호하다 → 머리 바깥에서 봤을 때 앞면이 되게 세운다(입술·귀 앞 회색 삼각형 방지)
            T_=V[G];g=np.cross(T_[:,1]-T_[:,0],T_[:,2]-T_[:,0]);g=nz(g);d=(g*nz(nn[G].sum(1))).sum(1);c_=T_.mean(1);rd_=c_-np.array([0,0,np.median(H['v'][:,2])]);rd_[:,1]=0;rd_=nz(rd_);mb=(np.abs(c_[:,0])<.07)&(np.abs(c_[:,1]-eyey+.110)<.03)&(c_[:,2]>zf-.09);mb&=np.abs(d)<.5;rd_[mb]=nz(rd_[mb]*[.5,0,1]);r_=(g*rd_).sum(1);amb=mb|((np.abs(d)<.35)&(np.abs(r_)>.1));flip=np.where(amb,r_>0,d>0);G=np.where(flip[:,None],G[:,::-1],G);uv=np.where(flip[:,None,None],uv[:,::-1],uv);print('  모호한 면 %d, 뒤집음 %d'%(amb.sum(),flip.sum()))
        idx=G.ravel();out.append((kind,V[idx],nn[idx],uv.reshape(-1,2),H['b'][j[:,0]][idx],H['w'][j[:,0]][idx],np.arange(len(idx)).reshape(-1,3),len(cells)));cells.append(im.astype(np.uint8));print('굽기 %s: %d→%d면, 그림 %d칸 중 %.0f%% 사용'%(kind,len(H['F']),len(F),size,100*ok.mean()))
    one(Hf,faces['face'],1014,'face');Hh=part(o,'hair');V,F=thin(Hh,faces['hair']);L=V[F].mean(1)[:,0]>=0
    for s in (L,~L): u,iv=np.unique(F[s],return_inverse=True);one(Hh,0,508,'hair',(V[u],iv.reshape(-1,3)))
    E=part(o,'eye');V,F=simp(E,faces['eye']);j=cKDTree(E['v']).query(V)[1];idx=F.ravel();eye=(V[idx],E['n'][j][idx],E['u'][j][idx],E['b'][j][idx],E['w'][j][idx],np.arange(len(idx)).reshape(-1,3),E['c'][j][idx])
    return out,cells,eye

def body(ID,n,W_,H_,color,skip=('face','hair','brow','eye','hand')):   # 몸·갑옷·옷도 확대용을 줄여 한 장에 굽는다. color(재질,이름)->색 함수
    D='sl/taw/%s/'%ID;o=json.load(open(D+'armor.json'));L=[m for m in o if m not in skip and len(o[m]['i'])>2];nf=np.array([len(o[m]['i'])//3 for m in L]);sh=nf**.72;sh=np.minimum(nf,np.maximum(40,n*sh/sh.sum())).astype(int);Vs=[];Ns=[];Fs=[];Ps=[];k=0;Bs=[];Ws=[];Hs=[]
    for t,(m,c) in enumerate(zip(L,sh)):
        H=part(o,m);V,F=thin(H,int(c));tr=cKDTree(H['v']);N=vnorm(V,F);d,j=tr.query(V,k=min(6,len(H['v'])));hn=H['n'][j]
        fl=(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])*H['n'][j[:,0]][F].mean(1)).sum()<0;N=-N if fl else N;gd=(hn*N[:,None]).sum(-1)>.1;wt=(gd+1e-6)/(d+5e-4);Vs.append(V);Ns.append(nz((hn*wt[...,None]).sum(1)));Fs.append(F+k);Ps+= [t]*len(F);Bs.append(H['b'][j[:,0]]);Ws.append(H['w'][j[:,0]]);Hs.append(H);k+=len(V)
    V=np.concatenate(Vs);N=np.concatenate(Ns);F=np.concatenate(Fs);Ps=np.array(Ps);B=np.concatenate(Bs);W=np.concatenate(Ws);G,uv=unwrap(V,F,W_,H_);im=np.zeros((H_,W_,4),np.float32);ok=np.zeros((H_,W_),bool)
    for t,m in enumerate(L):
        q=Ps==t;P,Nn,o_=raster(uv[q],V,N,G[q],W_,H_);o_&=~ok;I,BC,_=near(Hs[t],P[o_],Nn[o_]);cm=mixa(Hs[t],'c',I,BC);cq=color(m,mixa(Hs[t],'u',I,BC),mixa(Hs[t],'u2',I,BC),cm,Nn[o_]);un=cm[:,2]<.75;Qp=P[o_]
        if m.endswith('@') and un.any() and (~un).sum()>200:   # 원화가 안 닿은 자리는 단색 대신 가까운 원화 색으로(갑옷 얼룩 방지)
            g=np.where(~un)[0][::3];d_,j_=cKDTree(Qp[g]).query(Qp[un],k=12);cq=np.asarray(cq,float).copy();cq[un]=cq[g][j_].mean(1)*.94
        im[o_,:3]=cq;ok|=o_
    im[...,3]=255;im=fill(im,ok).clip(0,255).astype(np.uint8);idx=G.ravel();print('굽기 몸: %d→%d면, 그림 %.0f%% 사용'%(nf.sum(),len(F),100*ok.mean()));return V[idx],N[idx],uv.reshape(-1,2),B[idx],W[idx],np.arange(len(idx)).reshape(-1,3),im

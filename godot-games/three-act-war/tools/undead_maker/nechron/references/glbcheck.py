# 완성 파일(GLB) 검수기: 누가 만든 모델이든 GLB 하나만 넣으면 구조 흠을 센다. Godot 없이 numpy·scipy 만 쓴다
# 쓰는 법: python3 glbcheck.py 모델.glb [--json 결과.json]
# 합격 = 아래 '걸림'이 하나도 없음. 생김새(원화와 닮음)는 이 검사로 못 재므로 사람·AI 가 사진으로 따로 본다
import sys,json,struct,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
C_MM=15   # 이만큼 떨어져 있으면 떠 있는 조각으로 센다
LIM=dict(면_최대=16000,재질_최대=2,떠있는_조각=0,뒤집힌_면_퍼센트=1.5,찌그러진_면=0,이상한_숫자=0,무게_합_오류=0,늘어난_모서리_퍼센트=1.2,걷기뛰기_바닥_아래_mm=60)   # 열린 모서리(치맛단 등)와 쓰러짐·공격 때 무기가 땅에 닿는 것은 참고로만 적는다
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32};NC=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
def load(p):
    b=open(p,'rb').read();assert b[:4]==b'glTF','GLB 가 아님';n=struct.unpack('<I',b[12:16])[0];J=json.loads(b[20:20+n]);B=b[20+n+8:]
    def acc(i):
        a=J['accessors'][i];t=CT[a['componentType']];k=NC[a['type']]
        if 'bufferView' not in a: return np.zeros((a['count'],k))
        v=J['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);s=v.get('byteStride',0) or t().nbytes*k;x=np.ndarray((a['count'],k),t,B,o,(s,t().nbytes)).copy()
        if a.get('normalized'): x=x.astype(float)/np.iinfo(t).max
        return x
    return J,acc
def quat(q): x,y,z,w=q.T;return np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],1).reshape(-1,3,3)
def trs(nd,t=None,r=None,s=None):
    if 'matrix' in nd and t is None and r is None and s is None: return np.array(nd['matrix'],float).reshape(4,4).T
    t=np.array(nd.get('translation',[0,0,0]),float) if t is None else t;r=np.array(nd.get('rotation',[0,0,0,1]),float) if r is None else r;s=np.array(nd.get('scale',[1,1,1]),float) if s is None else s
    M=np.eye(4);M[:3,:3]=quat(r[None]/np.linalg.norm(r))[0]*s;M[:3,3]=t;return M
def check(p):
    J,acc=load(p);R={};N=J['nodes'];par={c:i for i,n in enumerate(N) for c in n.get('children',[])}
    def world(loc):
        W={}
        def g(i):
            if i not in W: W[i]=(g(par[i]) if i in par else np.eye(4))@loc[i]
            return W[i]
        return [g(i) for i in range(len(N))]
    rest=[trs(n) for n in N];P=[];Nn=[];F=[];Jt=[];Wt=[];k=0;bad=0;mats=set();wsum=0;SK=[];prims=0
    for i,nd in enumerate(N):
        if 'mesh' not in nd: continue
        for q in J['meshes'][nd['mesh']]['primitives']:
            a=q['attributes'];v=acc(a['POSITION']).astype(float);n=acc(a['NORMAL']).astype(float) if 'NORMAL' in a else np.zeros_like(v);f=acc(q['indices']).astype(int).reshape(-1,3) if 'indices' in q else np.arange(len(v)).reshape(-1,3);prims+=1
            bad+=int((~np.isfinite(v)).any(1).sum()+(~np.isfinite(n)).any(1).sum());mats.add(q.get('material'))
            if 'JOINTS_0' in a and 'skin' in nd: j=acc(a['JOINTS_0']).astype(int);w=acc(a['WEIGHTS_0']).astype(float);wsum+=int((np.abs(w.sum(1)-1)>.02).sum());sk=J['skins'][nd['skin']];SK.append((k,k+len(v),sk['joints'],acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)))
            else: j=np.zeros((len(v),4),int);w=np.zeros((len(v),4));SK.append((k,k+len(v),None,i))
            P.append(v);Nn.append(n);F.append(f+k);Jt.append(j);Wt.append(w);k+=len(v)
    P,Nn,F,Jt,Wt=map(np.concatenate,(P,Nn,F,Jt,Wt))
    def skin(loc):
        W=world(loc);o=np.zeros_like(P)
        for a,b,js,ib in SK:
            v=np.c_[P[a:b],np.ones(b-a)]
            if js is None: o[a:b]=(v@W[ib].T)[:,:3];continue
            M=np.stack([W[x] for x in js])@ib;o[a:b]=np.einsum('nk,nkij,nj->ni',Wt[a:b],M[Jt[a:b]],v)[:,:3]
        return o
    V=skin(rest);H=np.ptp(V[:,1]);mm=H/1900.   # 사람 키 1.9m 로 환산한 1mm
    R['면']=len(F);R['재질']=len(mats);R['이상한_숫자']=bad;R['무게_합_오류']=wsum
    _,wd=np.unique((P/max(np.ptp(P,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);wd=wd.ravel();G=wd[F];dg=(G[:,0]==G[:,1])|(G[:,1]==G[:,2])|(G[:,0]==G[:,2]);R['찌그러진_면']=int(dg.sum());G=G[~dg];Fg=F[~dg]
    e=np.sort(np.r_[G[:,:2],G[:,1:],G[:,[2,0]]],1);u,c=np.unique(e,axis=0,return_counts=True);R['열린_모서리_퍼센트']=round(100*(c==1).sum()/len(u),2)
    gn=np.cross(P[Fg[:,1]]-P[Fg[:,0]],P[Fg[:,2]]-P[Fg[:,0]]);ar=np.linalg.norm(gn,axis=1);ok=ar>1e-12;d=(gn*Nn[Fg].mean(1)).sum(1)/np.maximum(ar,1e-12);R['뒤집힌_면_퍼센트']=round(100*ar[ok&(d<-.2)].sum()/ar.sum(),2)
    nu=wd.max()+1;_,l=connected_components(coo_matrix((np.ones(len(G)*2),(np.r_[G[:,0],G[:,1]],np.r_[G[:,1],G[:,2]])),shape=(nu,nu)),False);lf=l[G[:,0]];cnt=np.bincount(lf);T3=V[Fg];bc=np.array([[1,0,0],[0,1,0],[0,0,1],[.5,.5,0],[0,.5,.5],[.5,0,.5],[1/3,1/3,1/3],[.66,.17,.17],[.17,.66,.17],[.17,.17,.66]]);pts=np.einsum('bk,nkj->nbj',bc,T3).reshape(-1,3);pl=np.repeat(lf,10);fl=[];big=np.argmax(cnt)
    for i in np.where((cnt>0)&(cnt<400))[0]:   # 본체에서 떨어진 작은 조각
        q=pts[pl==i];r=pts[pl!=i];dd=cKDTree(r[::1]).query(q)[0].min()/mm
        if dd>C_MM: fl.append(dict(면=int(cnt[i]),떨어진_mm=round(float(dd)),자리=(q.mean(0)/mm).round().tolist()))
    R['떠있는_조각']=len(fl);R['떠있는_조각_목록']=fl[:12]
    ed=u[c==2];rep=np.zeros(nu,int);rep[wd]=np.arange(len(wd));A=rep[ed[:,0]];Bv=rep[ed[:,1]];L0=np.linalg.norm(V[A]-V[Bv],axis=1);AN={}
    for an in J.get('animations',[]):
        ch=[]
        for x in an['channels']:
            s=an['samplers'][x['sampler']];ch.append((x['target'].get('node'),x['target']['path'],acc(s['input']).ravel().astype(float),acc(s['output']).astype(float),s.get('interpolation','LINEAR')))
        T=max(c_[2][-1] for c_ in ch);w1=0.;lo=1e9
        for t in np.linspace(0,T,9):
            loc=list(rest);S={}
            for nd,pa,ti,va,ip in ch:
                if nd is None or pa=='weights': continue
                if ip=='CUBICSPLINE': va=va.reshape(len(ti),3,-1)[:,1]
                i=int(np.clip(np.searchsorted(ti,t)-1,0,max(len(ti)-2,0)));j=min(i+1,len(ti)-1);h=0 if j==i else np.clip((t-ti[i])/(ti[j]-ti[i]),0,1);a_,b_=va[i],va[j]
                if pa=='rotation' and a_@b_<0: b_=-b_
                S.setdefault(nd,{})[pa]=a_*(1-h)+b_*h
            for nd,x in S.items(): loc[nd]=trs({k_:v_ for k_,v_ in N[nd].items() if k_!='matrix'},x.get('translation'),x.get('rotation'),x.get('scale'))
            O=skin(loc);L=np.linalg.norm(O[A]-O[Bv],axis=1);st=(L>L0*2.2)&(L-L0>25*mm);w1=max(w1,100*st.mean());lo=min(lo,np.percentile(O[:,1],.2))
        AN[an['name']]=dict(늘어난_모서리_퍼센트=round(float(w1),2),가장_낮은_곳_mm=round(float((lo-V[:,1].min())/mm)))
    R['동작']=AN;R['늘어난_모서리_퍼센트']=max([a['늘어난_모서리_퍼센트'] for a in AN.values()] or [0]);R['걷기뛰기_바닥_아래_mm']=max([-a['가장_낮은_곳_mm'] for k_,a in AN.items() if k_.lower() in('idle','walk','run','trot')]+[0])
    F_=[];val=dict(R,면_최대=R['면'],재질_최대=R['재질'])
    for k_,m in LIM.items():
        if val[k_]>m: F_.append('%s %s (기준 %s 이하)'%(k_.replace('_',' '),val[k_],m))
    R['걸림']=F_;R['판정']='구조 합격' if not F_ else '구조 불합격';return R
if __name__=='__main__':
    R=check(sys.argv[1]);print(sys.argv[1].split('/')[-1],R['판정'],'| 면',R['면'],'재질',R['재질'],'동작',len(R['동작']))
    for x in R['걸림']: print('   걸림',x)
    w=sorted(R['동작'].items(),key=lambda t:-t[1]['늘어난_모서리_퍼센트'])[:3];print('   많이 늘어나는 동작:',', '.join('%s %.2f%%'%(a,b['늘어난_모서리_퍼센트']) for a,b in w))
    for x in R['떠있는_조각_목록'][:5]: print('   뜬 조각',x)
    if '--json' in sys.argv: json.dump(R,open(sys.argv[sys.argv.index('--json')+1],'w'),ensure_ascii=False,indent=1)

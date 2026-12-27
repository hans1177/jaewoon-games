"""옷 뚫림 재기: 대표 동작마다 겉옷 정점이 안쪽 옷 표면 뒤로 2mm 넘게 들어간 비율"""
import sys; sex=sys.argv[1]; sys.argv=['x',sex]
import pickle,struct,json; from build import *; import action,stance
G_=pickle.load(open(f'parts_{sex}.pkl','rb')); P={p['name']:p for p in G_}
V,M=person(sex); r=rig_of(V); gy=V[list(JV['joint-ground'])].mean(0)[1]*S; H={n:r['head'][n]-np.array([0,gy,0]) for n in NAMES}; H['Root']=np.zeros(3); r2={'names':NAMES,'parent':r['parent'],'head':H}; H_=np.array([H[n] for n in NAMES])
clip={}
for n in ('walk','run'):
    f={'m':{'walk':'35_01','run':'35_17'},'f':{'walk':'07_01','run':'09_01'}}[sex][n]; Q,ro,sp,L,_=convert(f'cmu/{f}.bvh',r2,None,True); clip[n]=(stance.plant(r2,stance.soften(Q,2),ro,sp,L),ro)
for n in ('blade_1','blade_3','heavy_1','pole_1','shield_3','dodge','down'): b,k,_=action.A[n]; Q,ro,*_=action.play(r2,[(t,dict(c)) for t,c in k],b); clip[n]=(Q,ro)
def skin(p,Gm,Pm):
    top=np.argsort(-p['W'],1)[:,:4]; w=np.take_along_axis(p['W'],top,1); w/=np.maximum(w.sum(1,keepdims=True),1e-9); q=p['p'][:,None]-H_[top]; return ((np.einsum('vkij,vkj->vki',Gm[top],q)+Pm[top])*w[:,:,None]).sum(1)
PAIR=[('jerkin','doublet'),('jerkin_skirt','hose'),('coat','doublet'),('coat_skirt','hose'),('caftan','doublet'),('caftan_skirt','wide'),('belt','doublet'),('sash','doublet'),('boots_tall','hose'),('shoes_low','hose')]
for o,i in PAIR:
    res={}; A_,B_=P[o],P[i]
    for n,(Q,ro) in clip.items():
        bad=0;tot=0;mx=0
        for t in np.linspace(0,len(ro)-1,9).astype(int):
            Gd,Pd=fk(r2,Q,ro,t); Gm=np.array([Gd[x] for x in NAMES]); Pm=np.array([Pd[x] for x in NAMES]); a,b=skin(A_,Gm,Pm),skin(B_,Gm,Pm); nb=vnormals(b,B_['t']); d,ix=cKDTree(b).query(a); s_=((a-b[ix])*nb[ix]).sum(1); ok=d<.05; bad+=((s_<-.003)&ok).sum(); tot+=len(a); mx=max(mx,-(s_[ok].min() if ok.any() else 0))
        res[n]=(round(100*bad/tot,1),round(mx*1000))
    print(f'{o:13s}<-{i:8s}',' '.join(f'{k}:{v[0]}%/{v[1]}mm' for k,v in res.items()))

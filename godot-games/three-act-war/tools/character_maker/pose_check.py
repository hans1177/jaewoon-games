# 자세 검사기: 모델의 모든 동작을 재서 손목 꺾임·바닥 뚫림·뜬 발을 찾는다
# python3 pose_check.py 모델.glb [모델2.glb …] [--json 결과.json]
#   손목: 쉬는 자세보다 굽은 각도(비틀림 제외) 서 있는 동작 26도, 싸우고 쓰러지는 동작 48도 넘으면 미달 / 바닥: 발끝 -55mm, 무기·옷 -60mm 아래면 미달 / 뜬 발: 서 있는 동작에서 가장 낮은 발이 40mm 넘게 뜨면 미달
import sys,os,json
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from head_swap import load,acc
from wrist_ease import qm,inv,swing_twist
STAND=('idle','ready','walk','attack','attack2','attack3','parry','clash','block','victory')
def mats(t,q,s):
    a,b,c,w=np.moveaxis(q,-1,0);R=np.stack([np.stack([1-2*(b*b+c*c),2*(a*b-c*w),2*(a*c+b*w)],-1),np.stack([2*(a*b+c*w),1-2*(a*a+c*c),2*(b*c-a*w)],-1),np.stack([2*(a*c-b*w),2*(b*c+a*w),1-2*(a*a+b*b)],-1)],-2)*s[...,None,:];m=np.zeros(t.shape[:-1]+(4,4));m[...,:3,:3]=R;m[...,:3,3]=t;m[...,3,3]=1;return m
def sample(J,B,an,T):   # 모든 마디의 움직임을 같은 시각들로 뽑는다
    N=J['nodes'];n=len(N);k=len(T);P=dict(translation=np.array([x.get('translation',[0,0,0]) for x in N],float)[:,None].repeat(k,1),rotation=np.array([x.get('rotation',[0,0,0,1]) for x in N],float)[:,None].repeat(k,1),scale=np.array([x.get('scale',[1,1,1]) for x in N],float)[:,None].repeat(k,1))
    for c in an['channels']:
        i=c['target'].get('node');p=c['target']['path']
        if i is None or p not in P: continue
        sm=an['samplers'][c['sampler']];t=acc(J,B,sm['input']).ravel().astype(float);o=acc(J,B,sm['output']).astype(float)
        if sm.get('interpolation')=='CUBICSPLINE': o=o[1::3]
        if len(t)==1: P[p][i]=o[0];continue
        a=np.clip(np.searchsorted(t,T)-1,0,len(t)-2);f=np.clip((T-t[a])/np.maximum(t[a+1]-t[a],1e-9),0,1)[:,None]
        if sm.get('interpolation')=='STEP': f=f*0
        u,v=o[a],o[a+1]
        if p=='rotation': v=np.where((u*v).sum(1,keepdims=True)<0,-v,v)
        r=u*(1-f)+v*f;P[p][i]=r/np.linalg.norm(r,axis=1,keepdims=True) if p=='rotation' else r
    par={c:i for i,x in enumerate(N) for c in x.get('children',[])};L=mats(P['translation'],P['rotation'],P['scale']);G=[None]*n
    def g(i):
        if G[i] is None: G[i]=L[i] if i not in par else g(par[i])@L[i]
        return G[i]
    return P,np.stack([g(i) for i in range(n)])
def check(path,fps=12):
    J,B=load(path);N=J['nodes'];out=[];V=[];K=[]
    for x in N:
        if 'mesh' not in x or 'skin' not in x: continue
        sk=J['skins'][x['skin']];ib=acc(J,B,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);nm=np.array([N[i].get('name') or '' for i in sk['joints']])
        for p in J['meshes'][x['mesh']]['primitives']:
            a=p['attributes'];v=acc(J,B,a['POSITION']).astype(float);j=acc(J,B,a['JOINTS_0']).astype(int);w=acc(J,B,a['WEIGHTS_0']).astype(float);st=max(1,len(v)//5000);v,j,w=v[::st],j[::st],w[::st];w/=w.sum(1,keepdims=True);V.append((v,np.array(sk['joints'])[j],w,ib[j],nm[j[np.arange(len(j)),w.argmax(1)]]))
    ix={x.get('name'):i for i,x in enumerate(N)}
    for an in J['animations']:
        T1=max(float(acc(J,B,s['input']).max()) for s in an['samplers']);T=np.linspace(0,T1,max(4,int(T1*fps)));P,G=sample(J,B,an,T);r=dict(동작=an['name'])
        for h in 'rl':
            for pre in('','rider_'):
                i=ix.get(pre+'hand_'+h)
                if i is None: continue
                rest=np.array(N[i].get('rotation',[0,0,0,1]),float);kid=[N[c] for c in N[i].get('children',[]) if any(q in (N[c].get('name') or '') for q in('middle','index'))];ax=np.array(kid[0]['translation'] if kid else [0,1,0],float);ax/=np.linalg.norm(ax);d=qm(np.broadcast_to(inv(rest),P['rotation'][i].shape),P['rotation'][i]);sw,_=swing_twist(d,ax);r['손목_'+h]=round(float(2*np.degrees(np.arccos(np.clip(np.abs(sw[:,3]),0,1)).max())))
        lo={'발':[], '무기':[], '옷·몸':[]}
        for v,j,w,ib,dom in V:
            hv=np.c_[v,np.ones(len(v))];Y=np.zeros((len(T),len(v)))
            for q in range(j.shape[1]): M=G[j[:,q]][:,:,1]@ib[:,q] if False else np.einsum('vka,vab->vkb',G[j[:,q]][:,:,1,:],ib[:,q]);Y+=w[:,q]*np.einsum('vkb,vb->kv',M,hv)
            foot=np.array([any(q in x for q in('foot','ball','toe','hoof','calf')) for x in dom]);wep=np.array([x.endswith(('hand_r','hand_l')) for x in dom])
            for n_,m in(('발',foot),('무기',wep),('옷·몸',~foot&~wep)):
                if m.any(): lo[n_].append(Y[:,m].min(1))
        for n_,y in lo.items():
            if y: y=np.min(y,0);r[n_]=round(float(y.min()*1000));
            if y is not None and len(y) and n_=='발' and an['name'] in STAND: r['뜬발']=round(float(y.max()*1000))
        bad=[]
        if max(r.get('손목_r',0),r.get('손목_l',0))>(26 if an['name'] in('idle','ready','walk','run') else 48): bad.append('손목')
        if r.get('발',0)<-55: bad.append('발 잠김')
        if r.get('무기',0)<-60: bad.append('무기 잠김')
        if r.get('옷·몸',0)<-60: bad.append('몸 잠김')
        if r.get('뜬발',0)>60 and an['name'] in STAND and 'rider_hand_r' not in ix: bad.append('뜬 발')
        r['미달']=bad;out.append(r)
    return out
if __name__=='__main__':
    a=sys.argv[1:];js=None
    if '--json' in a: i=a.index('--json');js=a[i+1];a=a[:i]+a[i+2:]
    R={}
    for f in a:
        k=os.path.basename(f)[:-4];R[k]=check(f);b=[r for r in R[k] if r['미달']];print('%-12s %d/%d 통과 '%(k,len(R[k])-len(b),len(R[k])),' | '.join('%s:%s(손목%s/%s 발%s 무기%s 몸%s)'%(r['동작'],'+'.join(r['미달']),r.get('손목_r','-'),r.get('손목_l','-'),r.get('발','-'),r.get('무기','-'),r.get('옷·몸','-')) for r in b),flush=True)
    if js: json.dump(R,open(js,'w'),ensure_ascii=False,indent=1)

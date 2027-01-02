# 몸 검사: 원화와 견주는 그림 검사(inspector)로는 안 보이는 몸 자체의 결함을 숫자로 찾는다
# 쓰는 법: python3 bodycheck.py <이름>  → sl/taw/<이름>/body.json, 불합격이면 끝 코드 1
import json,sys,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
k=sys.argv[1];D='sl/taw/%s/'%k;o=json.load(open(D+'armor.json'));J={a:np.array(b) for a,b in json.load(open(D+'joints.json')).items()};R=[]
M={}
for m,q in o.items():
    V=np.array(q['v'],float).reshape(-1,3);F=np.array(q['i'],int).reshape(-1,3);n=len(V);M[m]=(V,F,np.array(q['b']).reshape(n,-1).astype(str),np.array(q['w'],float).reshape(n,-1))
def add(이름,값,기준,좋음): R.append(dict(항목=이름,값=round(float(값),2),기준=기준,합격=bool(좋음)))
def weld(V,F): _,i=np.unique(V.round(4),axis=0,return_inverse=True);i=i.ravel();P=np.zeros((i.max()+1,3));P[i]=V;g=i[F];return P,g[(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])]
# 1 귀: 접히거나 날카롭게 꺾인 모서리 비율, 좌우 크기
V,F,_,_=M['face'];P,g=weld(V,F);h=J['head'];n=np.cross(P[g[:,1]]-P[g[:,0]],P[g[:,2]]-P[g[:,0]]);n/=np.linalg.norm(n,axis=1)[:,None]+1e-12;E={}
for t,f in enumerate(g):
    for a,b in ((0,1),(1,2),(2,0)): E.setdefault((min(f[a],f[b]),max(f[a],f[b])),[]).append(t)
pr=np.array([x for x in E.values() if len(x)==2]);ec=np.array([(P[a]+P[b])/2 for (a,b),x in E.items() if len(x)==2]);side=np.abs(P[:,0]);top=np.percentile(side,99.5)
for nm,s in (('왼',1),('오른',-1)):
    me=ec[:,0]*s>top*.90;ang=np.degrees(np.arccos(np.clip((n[pr[me][:,0]]*n[pr[me][:,1]]).sum(1),-1,1)));add('귀 접힘 %s(%%)'%nm,100*(ang>70).mean() if me.sum()>20 else 100,'3 이하',me.sum()>20 and (ang>70).mean()<.03)
# 2 팔: 굽혔을 때 팔꿈치가 눌리지 않는지, 손목이 너무 가늘지 않은지
for sd,nm in (('l','왼'),('r','오른')):
    s_,e,w=J['upperarm_'+sd],J['lowerarm_'+sd],J['hand_'+sd];u=(e-s_)/np.linalg.norm(e-s_);v=(w-e)/np.linalg.norm(w-e);ax=np.cross(u,v);ax=ax/np.linalg.norm(ax) if np.linalg.norm(ax)>.05 else np.array([1.,0,0])
    def rot(a): K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]);return np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
    now=np.arccos(np.clip(u@v,-1,1));a=np.radians(100)-now;Vc,_,B,W=M['cloth@'];low=np.array([[x.split('_')[0] in('lowerarm','forearm','wrist','hand') and x.endswith(sd) for x in r] for r in B]);hl=np.array([[x=='elbow_h_'+sd for x in r] for r in B]);up=np.array([[x.split('_')[0] in('upperarm','shoulder') and x.endswith(sd) for x in r] for r in B]);arm=((low|hl|up)*W).sum(1)>.6
    Q=Vc[arm]-e;wl=(low*W).sum(1)[arm][:,None];wh=(hl*W).sum(1)[arm][:,None];Qb=Q*(1-wl-wh)+Q@rot(a).T*wl+Q@rot(a/2).T*wh
    near=np.abs(Q@((u+v)/np.linalg.norm(u+v)))<.016
    if near.sum()<8: add('팔꿈치 %s'%nm,0,'소매 못 찾음',False);continue
    th=lambda X:np.percentile(np.linalg.norm(X-X.mean(0),axis=1),60);add('굽힌 팔꿈치 굵기 %s(%%)'%nm,100*th(Qb[near])/th(Q[near]),'78 이상',th(Qb[near])/th(Q[near])>=.78)
    Lf=np.linalg.norm(w-e);z=Q@v;rr=np.linalg.norm(Q-z[:,None]*v,axis=1);f1=np.abs(z-Lf*.25)<.03;fr=np.percentile(rr[f1],70) if f1.sum()>5 else .06;Vh=M['hand'][0]-w;zh=Vh@v;q=(np.abs(zh)<.014)&(np.linalg.norm(Vh,axis=1)<.12);wr=np.percentile(np.linalg.norm(Vh[q]-zh[q][:,None]*v,axis=1),80) if q.sum()>6 else 0;add('손목/팔뚝 굵기 %s(%%)'%nm,100*wr/fr,'60~92',.60<=wr/fr<=.92)
# 3 떠 있는 조각: 몸 어디에도 닿지 않는 작은 덩어리
allv=np.concatenate([x[0] for x in M.values()]);tr=cKDTree(allv);bad=0
for m,(V,F,_,_) in M.items():
    if m in('eye','hand') or len(F)<1: continue
    _,i=np.unique(V.round(4),axis=0,return_inverse=True);i=i.ravel();g=i[F];c,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(i.max()+1,)*2),False);l=l[i]
    for x in range(c):
        me=l==x
        if not 3<=me.sum()<60: continue
        d=tr.query(V[me],k=min(me.sum()+1,len(allv)))[0][:,-1].min();bad+=d>.012
add('떠 있는 조각(개)',bad,'0',bad==0)
ok=all(r['합격'] for r in R);json.dump(dict(판정='합격' if ok else '불합격',검사=R),open(D+'body.json','w'),ensure_ascii=False,indent=1)
print('몸 검사:','합격' if ok else '불합격')
for r in R: print('  ','통과' if r['합격'] else '걸림',r['항목'],r['값'],'(기준 %s)'%r['기준'])
sys.exit(0 if ok else 1)

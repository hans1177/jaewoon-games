"""걷기·달리기 다듬기와 생활 동작(CC0 Universal Animation Library). 사람이 만든 동작의 힘은 그대로 두고 고리만 매끈하게 잇는다."""
from stance import *
from motion import roty,Rq,q_of,cont,slerp,fk
import ual
FPS=60
qm=lambda a,b:np.stack([a[...,3]*b[...,0]+a[...,0]*b[...,3]+a[...,1]*b[...,2]-a[...,2]*b[...,1],a[...,3]*b[...,1]-a[...,0]*b[...,2]+a[...,1]*b[...,3]+a[...,2]*b[...,0],a[...,3]*b[...,2]+a[...,0]*b[...,1]-a[...,1]*b[...,0]+a[...,2]*b[...,3],a[...,3]*b[...,3]-a[...,0]*b[...,0]-a[...,1]*b[...,1]-a[...,2]*b[...,2]],-1)
def ax(v,a): a=np.atleast_1d(a)/2; return np.concatenate([np.array(v,float)[None]*np.sin(a)[:,None],np.cos(a)[:,None]],1)
def smooth(x,k):   # 고리 신호 부드럽게(마지막 장 = 첫 장)
    y=x[:-1].copy()
    for _ in range(k): y=(np.roll(y,1,0)+2*y+np.roll(y,-1,0))/4
    return np.concatenate([y,y[:1]])
def torso(rig,Q,root,run,yaw=.11,chest=.16,roll=.05,lean=0.):
    """골반은 나가는 다리 쪽으로 돌고, 가슴은 반대로 돌아 균형을 잡고, 머리는 앞을 지킨다. 디딤발 쪽으로 골반이 살짝 실린다"""
    N=len(root); F=[fk(rig,Q,root,t)[1] for t in range(N)]; a=np.array([np.arctan2((p['calf_l']-p['thigh_l'])[2],-(p['calf_l']-p['thigh_l'])[1])-np.arctan2((p['calf_r']-p['thigh_r'])[2],-(p['calf_r']-p['thigh_r'])[1]) for p in F]); a=smooth(a,6); a/=max(1e-6,np.abs(a).max()); d=np.gradient(np.r_[a[-3:-1],a,a[1:3]])[2:-2]; d=smooth(d,6); d/=max(1e-6,np.abs(d).max())
    o={k:v.copy() for k,v in Q.items()}; Y,X,Z=(0,1,0),(1,0,0),(0,0,1); p=-yaw*a; c=chest*a
    o['pelvis']=cont(nrm(qm(qm(ax(Y,p),ax(Z,roll*d)),qm(ax(X,np.full(N,lean*.35)),Q['pelvis']))))
    for i,n in enumerate(('spine_01','spine_02','spine_03')): o[n]=cont(nrm(qm(qm(ax(Y,(c-p)*[.25,.35,.40][i]),ax(Z,-roll*d*[.5,.4,.3][i])),qm(ax(X,np.full(N,lean*.22)),Q[n]))))
    o['neck_01']=cont(nrm(qm(ax(Y,-c*.45),qm(ax(X,np.full(N,-lean*.45)),Q['neck_01'])))); o['head']=cont(nrm(qm(ax(Y,-c*.55),qm(ax(X,np.full(N,-lean*.45)),Q['head']))))
    for sd in 'lr': o['thigh_'+sd]=cont(nrm(qm(qm(ax(X,np.full(N,-lean*.35)),ax(Y,-p)),Q['thigh_'+sd])))   # 골반이 돌아도 다리는 갈 길로
    r=root.copy(); r[:,0]+=.014*d*(0 if run else 1); return o,r
def loop(Q,root,k=10):   # 끝을 처음에 맞춰 이음매를 없앤다
    n=len(root); w=np.clip((np.arange(n)-(n-1-k))/k,0,1); w=(w*w*(3-2*w))[:,None]; o={}
    for x,q in Q.items(): e=np.tile(q[0]*(1 if (q[0]*q[-1]).sum()>=0 else -1),(n,1)); o[x]=cont(nrm(q*(1-w)+e*w))
    return o,root*(1-w)+root[0]*w
def get(rig,nm,a=0,b=None,rate=1.,lp=True):
    Q,R,T,L,_=ual.retarget(nm,rig,FPS); b=b or L; n=int(round((b-a)/rate*FPS))+1; x=np.clip(np.linspace(a,b,n)*FPS,0,len(R)-1); i=np.minimum(x.astype(int),len(R)-2); u=(x-i)[:,None]; q={k:cont(slerp(v[i],v[i+1],u)) for k,v in Q.items()}; r=R[i]*(1-u)+R[i+1]*u; t=T[i]*(1-u)+T[i+1]*u
    if lp: q,r=loop(q,r)
    return q,r,(n-1)/FPS,float(np.linalg.norm(t[-1]-t[0])/max(1e-6,(n-1)/FPS))
# 이름: (원본, 시작, 끝, 빠르기, 고리)
DAY={'idle_b':('Idle_Loop',0,None,1.,1),'idle_fold':('Idle_FoldArms_Loop',0,None,1.,1),'idle_rail':('Idle_Rail_Loop',0,None,1.,1),'talk':('Idle_Talking_Loop',0,None,1.,1),'sit':('Sitting_Idle_Loop',0,None,1.,1),'sit_talk':('Sitting_Talking_Loop',0,None,1.,1),
 'farm_harvest':('Farm_Harvest',0,None,1.15,0),'farm_seed':('Farm_PlantSeed',0,None,1.15,0),'farm_water':('Farm_Watering',0,None,1.,0),'kneel_work':('Fixing_Kneeling',0,None,1.,1),'give':('Interact',0,None,1.,0),'carry_walk':('Walk_Carry_Loop',0,None,1.,1),'sprint':('Jog_Fwd_Loop',0,None,1.,1),'chop_tree':('TreeChopping_Loop',0,None,1.,1)}
def clips(rig): 
    o={}
    for k,(nm,a,b,r,lp) in DAY.items(): o[k]=get(rig,nm,a,b,r,bool(lp))
    return o

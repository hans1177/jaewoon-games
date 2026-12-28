"""CMU 모션캡처 → 우리 뼈대(쉬는 자세 회전 = 0) 회전. 방향만 맞추는 정렬 + 순환 고리 + 발 미끄럼 보정"""
import numpy as np
from bvh import Bvh
from mhlib import nrm
MAP={'pelvis':'Hips','spine_01':'LowerBack','spine_02':'Spine','spine_03':'Spine1','neck_01':'Neck1','head':'Head',
 'clavicle_l':'LeftShoulder','upperarm_l':'LeftArm','lowerarm_l':'LeftForeArm','hand_l':'LeftHand','clavicle_r':'RightShoulder','upperarm_r':'RightArm','lowerarm_r':'RightForeArm','hand_r':'RightHand',
 'thigh_l':'LeftUpLeg','calf_l':'LeftLeg','foot_l':'LeftFoot','ball_l':'LeftToeBase','thigh_r':'RightUpLeg','calf_r':'RightLeg','foot_r':'RightFoot','ball_r':'RightToeBase'}
AIM={'upperarm':('Arm','ForeArm'),'lowerarm':('ForeArm','Hand'),'thigh':('UpLeg','Leg'),'calf':('Leg','Foot'),'foot':('Foot','ToeBase')}
def between(a,b):
    a,b=nrm(a),nrm(b); v=np.cross(a,b); c=a@b
    if c>0.99999: return np.eye(3)
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def roty(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def q_of(R):
    m=R; w=np.sqrt(np.maximum(0,1+m[...,0,0]+m[...,1,1]+m[...,2,2]))/2
    x=np.sqrt(np.maximum(0,1+m[...,0,0]-m[...,1,1]-m[...,2,2]))/2;y=np.sqrt(np.maximum(0,1-m[...,0,0]+m[...,1,1]-m[...,2,2]))/2;z=np.sqrt(np.maximum(0,1-m[...,0,0]-m[...,1,1]+m[...,2,2]))/2
    x=np.copysign(x,m[...,2,1]-m[...,1,2]);y=np.copysign(y,m[...,0,2]-m[...,2,0]);z=np.copysign(z,m[...,1,0]-m[...,0,1])
    q=np.stack([x,y,z,w],-1); return q/np.linalg.norm(q,axis=-1,keepdims=True)
def cont(q):
    q=q.copy()
    for i in range(1,len(q)): q[i]=np.where((q[i]*q[i-1]).sum(-1,keepdims=True)<0,-q[i],q[i])
    return q
def slerp(a,b,t):
    d=(a*b).sum(-1,keepdims=True); b=np.where(d<0,-b,b); q=a*(1-t)+b*t; return q/np.linalg.norm(q,axis=-1,keepdims=True)
def Rq(q):
    x,y,z,w=np.moveaxis(q,-1,0); return np.moveaxis(np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]),(0,1),(-2,-1))
def convert(file,rig,seg=None,cycle=True,step=4,arms=1.0,lean=0.0):
    """rig={'names','parent','head':{n:pos},'tail':{n:pos}} 단위 m, y위 z앞. 반환 {bone: quat[T,4]}, root[T,3], 속도, 길이"""
    mode=cycle if isinstance(cycle,tuple) else None   # ('loop',짧게,길게,가운데로) 제자리 반복 / ('once',빠르기)
    if mode: cycle=False
    b=Bvh(file); a,z=seg or (0,len(b.R)); R=b.R[a:z]; P=b.P[a:z]; I=b.i
    # 앞 방향을 +Z 로
    if cycle: d=P[-1,0]-P[0,0]; yaw=np.arctan2(d[0],d[2])
    else:
        side=(P[:,I['LeftArm']]-P[:,I['RightArm']])[:(24 if mode and mode[0]=='once' else None)].mean(0); yaw=np.arctan2(-side[2],side[0])
    Y=roty(-yaw); R=Y@R; P=np.einsum('ij,tnj->tni',Y,P)
    leg=lambda H,h:np.linalg.norm(H(h[0])-H(h[1]))+np.linalg.norm(H(h[1])-H(h[2]))
    sl=np.linalg.norm(b.off[I['LeftLeg']])+np.linalg.norm(b.off[I['LeftFoot']]); T=rig['head']
    tl=np.linalg.norm(T['thigh_l']-T['calf_l'])+np.linalg.norm(T['calf_l']-T['foot_l']); k=tl/sl
    G={}
    for t,s in MAP.items():
        A=np.eye(3); base=t[:-2] if t[-2]=='_' else t
        if base in AIM:
            sd=b.off[I[('Left' if t[-1]=='l' else 'Right')+AIM[base][1]]]; ch={'upperarm':'lowerarm','lowerarm':'hand','thigh':'calf','calf':'foot','foot':'ball'}[base]+t[-2:]
            A=between(T[ch]-T[t],sd)
        elif base=='ball': A=between((T['ball'+t[-2:]]-T['foot'+t[-2:]]),b.off[I[('Left' if t[-1]=='l' else 'Right')+'ToeBase']])
        elif base=='hand': A=between(T['hand'+t[-2:]]-T['lowerarm'+t[-2:]],b.off[I[('Left' if t[-1]=='l' else 'Right')+'Hand']])
        G[t]=R[:,I[s]]@A
    for sd in 'lr':   # 손목 잡음 줄이기: 팔뚝 + 손 회전 35%
        G['hand_'+sd]=Rq(slerp(q_of(G['lowerarm_'+sd]),q_of(G['hand_'+sd]),0.35))
    # 머리는 평균이 앞을 보게
    for n in ([] if mode else ['neck_01','head']):   # 평균 자세를 바로 세움: 고개가 기울거나 숙지 않게, 흔들림만 남긴다
        q=cont(q_of(G[n])); q0=q.mean(0);q0/=np.linalg.norm(q0); R0=Rq(q0); G[n]=G[n]@R0.T if n=='head' else (Rq(slerp(q0,np.array([0,0,0,1.]) if q0[3]>0 else np.array([0,0,0,-1.]),np.array([.6])))@R0.T)@G[n]
        if not cycle and not mode:   # 서 있을 때 두리번거림은 절반만
            q=cont(q_of(G[n])); I_=np.tile([0,0,0,1.],(len(q),1)); q=np.where(q[:,3:]<0,-q,q); G[n]=Rq(slerp(I_,q,np.full((len(q),1),.42)))
    Q={}
    for n in rig['names']:
        if n not in G: continue
        p=rig['parent'][n]
        L=G[n] if p not in G else np.swapaxes(G[p],-1,-2)@G[n]
        Q[n]=cont(q_of(L))
    root=(P[:,0]).copy()*k; n=len(root); dt=b.dt
    if mode:
        sp0=root[0].copy() if mode[0]=='once' else root.mean(0); root=root-np.array([sp0[0],0,sp0[2]])
        if mode[0]=='loop':
            F=np.concatenate([Q[x] for x in Q if x[:5] in('thigh','calf_','upper','lower','spine')],-1); best=None; lo,hi=int(mode[1]/dt),int(mode[2]/dt)
            for i in range(0,n-lo-8,4):
                f=F[i:min(n-7,i+hi)]; act=np.abs(np.diff(F[i:i+lo],axis=0)).sum()
                for j in range(i+lo,min(n-7,i+hi),3):
                    e=(((F[i]-F[j])**2).sum()+((F[i+5]-F[i]-F[j+5]+F[j])**2).sum()*8+((root[i]-root[j])**2).sum()*6)/(.4+act*.02)
                    if best is None or e<best[0]: best=(e,i,j)
            e,i,j=best; m=j-i; w=np.linspace(0,1,m+1)[:,None]
            for x in Q:
                q=Q[x][i:j+1].copy(); a0=q[0]; a1=q[-1]*(1 if (q[0]*q[-1]).sum()>=0 else -1); Q[x]=nrm(slerp(q,nrm(q+(a0-a1)[None]),w))
            r=root[i:j+1]-w*(root[j]-root[i]); r[:,[0,2]]-=r[:,[0,2]].mean(0); root=r; L=m*dt; err=e
        else: L=(n-1)*dt/mode[1]; err=0
        N=max(4,int(round(L*30))+1); ix=np.linspace(0,len(root)-1,N).round().astype(int)
        return {x:cont(q[ix]) for x,q in Q.items()},root[ix],0,L,err
    if cycle:
        F=np.concatenate([Q[x] for x in Q if x[:5] in('thigh','calf_','upper','lower')],-1); best=None
        run=np.linalg.norm(np.diff(root[:,[0,2]],axis=0),axis=1).mean()/dt>2.2
        for i in range(8,n-60,3):
            for j in range(i+int((.55 if run else .85)/dt),min(n-6,i+int((.95 if run else 1.5)/dt)),2):
                e=((F[i]-F[j])**2).sum()+((F[i+5]-F[i]-F[j+5]+F[j])**2).sum()*8+(root[i,1]-root[j,1])**2*30
                if best is None or e<best[0]: best=(e,i,j)
        e,i,j=best; m=j-i; sp=(root[j]-root[i]); 
        w=np.linspace(0,1,m+1)[:,None]
        for x in Q:   # 끝과 처음 차이를 고르게 나눠 이어 붙임
            q=Q[x][i:j+1].copy(); 
            a0=q[0]; a1=q[-1]*(1 if (q[0]*q[-1]).sum()>=0 else -1); q2=slerp(q,nrm(q+(a0-a1)[None]),w); Q[x]=nrm(q2)
        r=root[i:j+1]-w*sp; r[:,1]=root[i:j+1,1]-w[:,0]*(root[j,1]-root[i,1]); r[:,[0,2]]-=r[:,[0,2]].mean(0); speed=np.hypot(sp[0],sp[2])/(m*dt); root=r; L=m*dt; err=e
    else:
        sp0=root.mean(0); root=root-np.array([sp0[0],0,sp0[2]]); m=n-1; w=int(0.8/dt)
        t=np.linspace(0,1,w)[:,None]; t=t*t*(3-2*t)   # 끝 0.8초를 처음 앞부분과 섞기
        for x in Q: q=Q[x]; q[-w:]=slerp(q[-w:],q[:w],t); Q[x]=q[w-1:] if False else np.concatenate([q[w:],]) 
        root[-w:]=root[-w:]*(1-t)+root[:w]*t; root=root[w:]; speed=0; L=(len(root)-1)*dt; err=0
    ix=np.linspace(0,len(root)-1,int(round(L*30))+1).round().astype(int); ix[-1]=len(root)-1
    Q={x:cont(q[ix]) for x,q in Q.items()}; root=root[ix]
    for x in Q: Q[x][-1]=Q[x][0]*(1 if (Q[x][-2]*Q[x][0]).sum()>=0 else -1)
    root[-1]=root[0]
    return Q,root,speed,L,err
def fk(rig,Q,root,t):
    G={};P={}
    for n in rig['names']:
        p=rig['parent'][n]; l=Rq(Q[n][t]) if n in Q else np.eye(3)
        if not p: G[n]=np.eye(3) ; P[n]=np.zeros(3); continue
        P[n]=(root[t] if n=='pelvis' else P[p]+G[p]@(rig['head'][n]-rig['head'][p])); G[n]=G[p]@l
    return G,P

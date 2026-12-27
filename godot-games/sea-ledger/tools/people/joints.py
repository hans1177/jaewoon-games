"""관절 도우미 뼈: 팔꿈치·무릎·어깨·골반·손목이 꺾이거나 비틀릴 때 살이 빨대처럼 접히거나 사탕 봉지처럼 꼬이지 않게 한다.
 반 뼈(half): 접히는 자리에 절반만 도는 뼈를 하나 더 두어 두께를 지킨다. 비틀림 뼈(tw): 손목 비틀림을 아래팔 길이에 나눠 준다."""
import numpy as np
nrm=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
HALF=[]   # (이름, 부모, 도는 뼈, 부모 쪽 무게를 내주는 뼈들, 세기)
for s in 'lr': HALF+=[(f'elbow_h_{s}',f'upperarm_{s}',f'lowerarm_{s}',[f'upperarm_{s}'],.74),(f'knee_h_{s}',f'thigh_{s}',f'calf_{s}',[f'thigh_{s}'],.84),(f'shoulder_h_{s}',f'clavicle_{s}',f'upperarm_{s}',[f'clavicle_{s}','spine_03','spine_02'],.80),(f'hip_h_{s}','pelvis',f'thigh_{s}',['pelvis','spine_01'],.78),(f'wrist_h_{s}',f'lowerarm_{s}',f'hand_{s}',[f'lowerarm_{s}'],.70),(f'ankle_h_{s}',f'calf_{s}',f'foot_{s}',[f'calf_{s}'],.70)]
TW=[(f'forearm_tw_{s}',f'lowerarm_{s}',f'hand_{s}',.70) for s in 'lr']+[(f'upperarm_tw_{s}',f'clavicle_{s}',f'upperarm_{s}',0.) for s in 'lr']
HELP=[h[0] for h in HALF]+[t[0] for t in TW]
def heads(H):   # 도우미 뼈의 자리
    o={h[0]:H[h[2]] for h in HALF}
    for n,p,c,k in TW: o[n]=H[p]*.45+H[c]*.55 if n.startswith('forearm') else H[c]
    return o
PARENT={h[0]:h[1] for h in HALF}; PARENT.update({t[0]:t[1] for t in TW})
def weights(W,p,JI,H):
    """W (점, 53) → (점, 53+도우미)"""
    n=W.shape[1]; O=np.concatenate([W,np.zeros((len(W),len(HELP)))],1); ix={h:n+i for i,h in enumerate(HELP)}
    for nm,pa,ch,give,k in HALF:
        c=JI[ch]; g=[JI[x] for x in give]; a=O[:,g].sum(1); b=O[:,c]; w=2*np.minimum(a,b)*k; O[:,ix[nm]]+=w
        O[:,g]*=(1-np.where(a>1e-6,(w/2)/np.maximum(a,1e-6),0))[:,None]; O[:,c]-=w/2
    for nm,pa,ch,k in TW:
        if nm.startswith('forearm'):
            a,b=H[pa],H[ch]; f=np.clip((p-a)@(b-a)/((b-a)@(b-a)),0,1); t=np.clip((f-.12)/.80,0,1); t=t*t*(3-2*t); w=O[:,JI[pa]]*t; O[:,ix[nm]]+=w; O[:,JI[pa]]-=w
        else:   # 어깨 쪽 위팔은 비틀리지 않는다
            s=nm[-1]; a,b=H[ch],H['lowerarm_'+s]; f=np.clip((p-a)@(b-a)/((b-a)@(b-a)),0,1); t=np.clip(1-f/.60,0,1); w=O[:,JI[ch]]*t*.55; O[:,ix[nm]]+=w; O[:,JI[ch]]-=w
    return np.maximum(O,0)
def qmul(a,b): x1,y1,z1,w1=a.T; x2,y2,z2,w2=b.T; return np.stack([w1*x2+x1*w2+y1*z2-z1*y2,w1*y2-x1*z2+y1*w2+z1*x2,w1*z2+x1*y2-y1*x2+z1*w2,w1*w2-x1*x2-y1*y2-z1*z2],1)
def part(q,k):   # 회전의 k 만큼
    q=np.where(q[:,3:]<0,-q,q); a=np.arccos(np.clip(q[:,3],-1,1)); s=np.sin(a); ax=q[:,:3]/np.maximum(s,1e-6)[:,None]; o=np.concatenate([ax*np.sin(a*k)[:,None],np.cos(a*k)[:,None]],1); o[s<1e-5]=[0,0,0,1]; return o
def twist(q,ax): d=q[:,:3]@ax; o=np.concatenate([d[:,None]*ax,q[:,3:]],1); return nrm(o)
def tracks(Q,H):
    o={}
    for nm,pa,ch,give,k in HALF:
        if ch in Q: o[nm]=part(Q[ch],.5)
    for nm,pa,ch,k in TW:
        if ch not in Q: continue
        if nm.startswith('forearm'): o[nm]=part(twist(Q[ch],nrm(H[ch]-H[pa])),k)
        else:   # 위팔이 휘두른 방향은 따르되 제 축 비틀림은 뺀다
            ax=nrm(H['lowerarm_'+nm[-1]]-H[ch]); q=np.where(Q[ch][:,3:]<0,-Q[ch],Q[ch]); t=twist(q,ax); t[:,:3]*=-1; o[nm]=nrm(qmul(q,t))
    for n in o:
        for i in range(1,len(o[n])):
            if o[n][i]@o[n][i-1]<0: o[n][i]*=-1
    return o

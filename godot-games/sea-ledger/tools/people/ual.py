"""Quaternius Universal Animation Library 1·2 (CC0) → 우리 뼈대. 전문가가 손으로 만든 칼·주먹·방패·구르기 동작을 그대로 옮긴다."""
import json,struct,os,numpy as np
from motion import between,q_of,cont,slerp,Rq
nrm=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
HERE=os.path.dirname(os.path.abspath(__file__)); BODY=['pelvis','spine_01','spine_02','spine_03','neck_01','head']+[b+s for s in('_l','_r') for b in('clavicle','upperarm','lowerarm','hand','thigh','calf','foot','ball')]
class Lib:
    def __init__(s,f):
        d=open(f,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; s.J=json.loads(d[20:20+n]); s.B=d[28+n:]; J=s.J; s.N=J['nodes']; s.id={x.get('name','').lower():i for i,x in enumerate(s.N)}; s.pa={c:i for i,x in enumerate(s.N) for c in x.get('children',[])}; s.an={a['name']:a for a in J['animations']}
        sk=J['skins'][0]; IB=np.swapaxes(s.acc(sk['inverseBindMatrices']).reshape(-1,4,4),1,2); s.rest={}
        for j,m in zip(sk['joints'],IB): s.rest[s.N[j]['name'].lower()]=np.linalg.inv(m)
        for k in s.rest: s.rest[k][:3,:3]=nrm(s.rest[k][:3,:3].T).T
    def acc(s,i):
        a=s.J['accessors'][i]; v=s.J['bufferViews'][a['bufferView']]; c={'SCALAR':1,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); return np.frombuffer(s.B,'<f4',a['count']*c,o).reshape(a['count'],c).astype(float)
    def clip(s,nm,fps=60):
        """반환: {뼈: (T,3,3) 전역 회전}, {뼈: (T,3) 전역 자리}, 길이"""
        a=s.an[nm]; tr={}; L=0
        for c in a['channels']:
            q=a['samplers'][c['sampler']]; t=s.acc(q['input'])[:,0]; tr[(c['target']['node'],c['target']['path'])]=(t,s.acc(q['output'])); L=max(L,t[-1])
        T=np.arange(int(round(L*fps))+1)/fps; G={};P={}
        def val(i,p,df):
            if (i,p) not in tr: return np.tile(np.array(s.N[i].get(p,df),float),(len(T),1))
            t,v=tr[(i,p)]; 
            if len(t)==1: return np.tile(v[0],(len(T),1))
            k=np.clip(np.searchsorted(t,T,'right')-1,0,len(t)-2); u=np.clip((T-t[k])/(t[k+1]-t[k]),0,1)[:,None]
            return slerp(v[k],v[k+1],u) if p=='rotation' else v[k]*(1-u)+v[k+1]*u
        def go(i,R,O):
            r=R@Rq(val(i,'rotation',[0,0,0,1])); o=O+np.einsum('tij,tj->ti',R,val(i,'translation',[0,0,0])); n=s.N[i].get('name','').lower(); G[n]=r;P[n]=o
            for c in s.N[i].get('children',[]): go(c,r,o)
        for i in s.J['scenes'][0]['nodes']: go(i,np.tile(np.eye(3),(len(T),1,1)),np.zeros((len(T),3)))
        return G,P,L
_L={}
def lib(nm):
    for k in(1,2):
        if k not in _L: _L[k]=Lib(HERE+'/ual/%d.glb'%k)
        if nm in _L[k].an: return _L[k]
def frame(f,u): z=nrm(f); y=nrm(u-z*(u@z)); return np.stack([np.cross(y,z),y,z],1)
def retarget(nm,rig,fps=60):
    """반환 Q{뼈:(T,4)}, root(T,3) 골반(제자리), travel(T,3) 몸이 나아간 거리, 길이"""
    l=lib(nm); G,P,L=l.clip(nm,fps); H=rig['head']; S={k:v[:3,3] for k,v in l.rest.items()}; RR={k:v[:3,:3] for k,v in l.rest.items()}
    side=S['thigh_l']-S['thigh_r']; Y=np.eye(3) if side[0]>0 else np.diag([-1.,1,-1])
    O={}; nxt={'upperarm':'lowerarm','lowerarm':'hand','thigh':'calf','calf':'foot','foot':'ball','clavicle':'upperarm'}
    for n in BODY:
        b=n[:-2] if n[-2:] in('_l','_r') else n; s=n[-2:]; A=np.eye(3)
        if b in nxt:
            c=nxt[b]+s
            if b in('upperarm','lowerarm'): u=lambda D:np.cross(D['hand'+s]-D['lowerarm'+s],D['lowerarm'+s]-D['upperarm'+s])
            A=between(H[c]-H[n],Y@(S[c]-S[n]))
            if b=='clavicle': A=np.eye(3)
        elif b=='hand': fr=lambda D:frame(D['middle_01'+s]-D['hand'+s],D['index_01'+s]-D['pinky_01'+s]); A=Y@frame(S['middle_01'+s]-S['hand'+s],S['index_01'+s]-S['pinky_01'+s])@fr(H).T
        elif b=='ball': A=between(H['ball'+s]-H['foot'+s],Y@(S['ball'+s]-S['foot'+s]))
        O[n]=Y@G[n]@RR[n].T@Y.T@A
    Q={}
    for n in rig['names']:
        if n in O: p=rig['parent'][n]; Q[n]=cont(q_of(np.swapaxes(O[p],-1,-2)@O[n] if p in O else O[n]))
    leg=lambda D:np.linalg.norm(D['thigh_l']-D['calf_l'])+np.linalg.norm(D['calf_l']-D['foot_l']); k=leg(H)/leg(S)
    r0=P['root']; tv=(Y@(r0-r0[0]).T).T*k; root=(Y@(P['pelvis']-r0).T).T*k; root[:,1]=(P['pelvis'][:,1])*k+(H['pelvis'][1]-S['pelvis'][1]*k); tv[:,1]=0
    # 앞을 +Z 로
    return Q,root,tv,L,(P,k,Y)

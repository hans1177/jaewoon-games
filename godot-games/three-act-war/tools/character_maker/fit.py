# 체형 맞추기: 만든 모델과 원화의 윤곽을 겹쳐 보고 다리·몸통·머리 크기, 팔다리 굵기, 어깨·허리 폭을 스스로 찾는다
import numpy as np,json,sys,os,cv2
K=['legs','torso','head','calf','thigh','fore','upper','waist','width','foot','arml']
D0=dict.fromkeys(K,1.)
LO=dict(legs=.90,torso=.86,head=.74,calf=.66,thigh=.68,fore=.66,upper=.66,waist=.80,width=.80,foot=.76,arml=.9);HI=dict(legs=1.30,torso=1.18,head=1.14,calf=1.2,thigh=1.2,fore=1.25,upper=1.25,waist=1.15,width=1.15,foot=1.15,arml=1.3)
Z0,Z1,ZN,ZB=.935,1.43,1.49,1.07
def zmap(z,f):
    L,T=f['legs'],f['torso'];a=.06   # 발목 아래는 그대로
    return np.where(z<a,z,np.where(z<Z0,a+(z-a)*L,np.where(z<Z1,a+(Z0-a)*L+(z-Z0)*T,a+(Z0-a)*L+(Z1-Z0)*T+(z-Z1))))
def joints(J,f):
    O={}
    for n,p in J.items():
        q=np.array(p,float);z=q[2];arm=any(t in n for t in('arm','hand','index','middle','ring','pinky','thumb','elbow','wrist','shoulder'))
        q[0]*=1+(f['width']-1)*(1. if z>.9 else 0);q[2]=float(zmap(np.array(z),f)) if not arm else float(zmap(np.array(J['upperarm_l'][2]),f)+(z-J['upperarm_l'][2]));O[n]=q
    if f['arml']!=1:
        for s in('l','r'):
            p=O['upperarm_'+s].copy();h=O['hand_'+s].copy();L=np.linalg.norm(h-p);d=(h-p)/L
            for n in O:
                if n.endswith('_'+s) and any(t in n for t in ARM) and not n.startswith('clavicle'): O[n]=O[n]+d*min(max((O[n]-p)@d,0),L)*(f['arml']-1)
    return O
ARM=('upperarm','lowerarm','forearm','hand','elbow','wrist','shoulder_h')+('index','middle','ring','pinky','thumb');FING=('index','middle','ring','pinky','thumb')
AX=lambda s:[('calf','calf_'+s,'foot_'+s,('calf_'+s,'ankle_h_'+s)),('thigh','thigh_'+s,'calf_'+s,('thigh_'+s,'hip_h_'+s,'knee_h_'+s)),('upper','upperarm_'+s,'lowerarm_'+s,('upperarm_'+s,'upperarm_tw_'+s,'shoulder_h_'+s)),('fore','lowerarm_'+s,'hand_'+s,('lowerarm_'+s,'forearm_tw_'+s,'elbow_h_'+s,'wrist_h_'+s))]
def pack(W):   # 점마다 뼈 무게를 표로
    g={};n=len(W)
    for i,d in enumerate(W):
        for k,v in d.items(): g.setdefault(k,np.zeros(n))[i]=v
    return g
def warp(V,g,J,f):
    V=np.array(V,float);n=len(V);z=np.zeros(n);G=lambda ks:sum((g[k] for k in ks if k in g),z)
    for s in('l','r'):
        for key,a,b,ks in AX(s):
            w=G(ks)
            if f[key]==1 or not w.any(): continue
            p,q=np.array(J[a]),np.array(J[b]);d=(q-p)/np.linalg.norm(q-p);t=(V-p)@d;c=p+t[:,None]*d;V=c+(V-c)*(1+(f[key]-1)*np.clip(w,0,1))[:,None]
        w=G(('foot_'+s,'ball_'+s))
        if f['foot']!=1 and w.any(): c=np.array(J['foot_'+s])*[1,1,0];V=V+(V-c)*((f['foot']-1)*np.clip(w,0,1))[:,None]
    body=1-np.clip(G([k for k in g if any(t in k for t in('arm','hand','index','middle','ring','pinky','thumb','elbow','wrist'))]),0,1)
    bell=np.exp(-((V[:,2]-ZB)/.11)**2)*body;V[:,0]*=1+(f['waist']-1)*bell;V[:,1]=-.02+(V[:,1]+.02)*(1+(f['waist']-1)*.7*bell)
    hd=np.clip(G(('head',)),0,1)+np.clip(G(('neck_01',)),0,1)*np.clip((V[:,2]-1.46)/.06,0,1);hd=np.clip(hd,0,1);pv=np.array([0,-.03,ZN]);V=V+(V-pv)*((f['head']-1)*hd)[:,None]
    up=np.clip((V[:,2]-.86)/.1,0,1)*(1-hd);arm=1-body;V[:,0]*=1+(f['width']-1)*np.maximum(up,arm)*(1-hd)
    zs=J['upperarm_l'][2];za=zmap(np.array(zs),f)+(V[:,2]-zs);V[:,2]=zmap(V[:,2],f)*(1-arm)+za*arm
    if f['arml']!=1:
        J2=joints(J,{**f,'arml':1.})
        for s in('l','r'):
            w=np.clip(sum((g[k] for k in g if k.endswith('_'+s) and any(t in k for t in ARM)),z),0,1);p=J2['upperarm_'+s];h=J2['hand_'+s];L=np.linalg.norm(h-p);d=(h-p)/L;V=V+(d[None]*(np.clip((V-p)@d,0,L)*(f['arml']-1)*w)[:,None])
    return V
def raster(V,F,ax,H,sc,ox,oz):
    P=np.stack([V[:,ax[0]]*ax[1]*sc+ox,oz-V[:,2]*sc],1);im=np.zeros((H,int(ox*2)),np.uint8);[cv2.fillConvexPoly(im,t_,255,shift=3) for t_ in (P[F]*8).round().astype(np.int32)];return im>0
def load(d):
    q=np.load(d+'canon.npz',allow_pickle=True);return q['V'],q['F'],q['g'].item(),q['J'].item()
def target(RC,H=400):
    sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import sheets
    im=cv2.cvtColor(cv2.imread(RC['art']['body']),cv2.COLOR_BGR2RGB);F,_=sheets.split(im);O=[]
    for x0,y0,x1,y1,m in F[:2]:
        m=m[y0:y1,x0:x1];h=y1-y0;k=H/h;q=cv2.resize(m.astype(np.uint8),(int(m.shape[1]*k),H),interpolation=cv2.INTER_AREA)>0;ft=np.where(q[int(H*.95):].any(0))[0];O.append((q,(ft[0]+ft[-1])/2))
    return O
def run(rec):
    from scipy.optimize import minimize
    RC=json.load(open(rec));d='sl/taw/%s/'%RC['id'];V,F,g,J=load(d);fr=RC.get('frame',1.);H=400;T=target(RC,H);n=len(V)
    # 빠르게: 면을 솎는다
    pass
    arm={s:sum((g[k] for k in g if k.endswith('_'+s) and any(t in k for t in('arm','hand','index','middle','ring','pinky','thumb','elbow','wrist'))),np.zeros(n)) for s in('l','r')}
    def pose(f,th):
        W=warp(V,g,J,f);J2=joints(J,f)
        for s,sg in(('l',1),('r',-1)):
            c=J2['upperarm_'+s];a=th*sg*np.clip(arm[s],0,1);x,z=W[:,0]-c[0],W[:,2]-c[2];W[:,0]=c[0]+x*np.cos(a)+z*np.sin(a);W[:,2]=c[2]-x*np.sin(a)+z*np.cos(a)
        W[:,:2]*=fr;return W
    def cost(p,full=False):
        f=dict(zip(K,p[:len(K)]));W=pose(f,p[-1]);lo,hi=W[:,2].min(),W[:,2].max();sc=H/(hi-lo);R=[]
        for (t,cx),ax in zip(T,((0,1),(1,-1))):
            m=raster(W,F,ax,H,sc,260,hi*sc);m=cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((3,3)))>0;ft=np.where(m[int(H*.95):].any(0))[0];c=(ft[0]+ft[-1])/2;q=np.zeros_like(m);o=int(round(c-cx));a0=max(0,o);b0=min(q.shape[1],o+t.shape[1]);q[:,a0:b0]=t[:,a0-o:b0-o];R.append((q&m).sum()/(q|m).sum());
            if full: full_.append(np.dstack([q*255,m*200,m*200]).astype(np.uint8))
        reg=sum((v-1)**2 for v in p[:len(K)])*.10;return 1-(R[0]*.65+R[1]*.35)+reg,R
    full_=[];p=np.array([1.]*len(K)+[0.]);c0,R0=cost(p,True);B0=full_;lo=np.array([LO[k] for k in K]+[-.5]);hi=np.array([HI[k] for k in K]+[.5]);best=c0;st=np.array([.08]*len(K)+[.12]);n_=0
    for it in range(7):   # 한 값씩 움직여 보며 더 겹치는 쪽으로
        for i in [0,1,2,11,10,8,7,4,3,6,5,9]:
            for s in(1,-1):
                while True:
                    q=p.copy();q[i]=np.clip(q[i]+s*st[i],lo[i],hi[i])
                    if q[i]==p[i]: break
                    c,_=cost(q);n_+=1
                    if c<best-1e-5: best,p=c,q
                    else: break
        st*=.6
    full_=[];c1,R1=cost(p,True);f={k:round(float(v),3) for k,v in zip(K,p)};
    if RC.get('sex')=='f':
        for k_,m_ in (('head',.92),('width',1.05),('upper',1.06),('fore',1.07),('thigh',1.06),('calf',1.05)): f[k_]=round(f[k_]*m_,3)   # 작은 화면에서 머리가 커 보이지 않게: 여자 몸은 머리를 줄이고 어깨·팔다리를 조금 키운다
    W_=pose(f,0.);f['scale']=round(float(RC.get('height',1.84)/(W_[:,2].max()-W_[:,2].min())),3);RC['fit']=f;RC['score']={'윤곽_전':[round(float(r),3) for r in R0],'윤곽_후':[round(float(r),3) for r in R1]};json.dump(RC,open(rec,'w'),ensure_ascii=False,indent=1)
    cv2.imwrite(d+'fit.png',cv2.cvtColor(np.hstack(B0+full_),cv2.COLOR_RGB2BGR));print(RC['name'],'윤곽 겹침 정면 %.0f%%→%.0f%%, 옆 %.0f%%→%.0f%% (%d번 시도)'%(R0[0]*100,R1[0]*100,R0[1]*100,R1[1]*100,n_),f)
if __name__=='__main__': run(sys.argv[1])

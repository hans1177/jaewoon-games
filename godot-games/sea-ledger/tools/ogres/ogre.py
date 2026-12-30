#!/usr/bin/env python3
"""큰 사람형 괴물 제작기(뼈대 HB). 정면 시트 한 장 → 키·팔다리 길이·굵기를 재서 사람 뼈대(69개)를 늘이고, 그 위에 살을 붙여 겉무늬를 입힌다.
동작은 사람 것을 그대로 쓴다(뼈 이름·쉬는 자세가 같다). 사용: python3 ogre.py <종|all> <출력> <human_m.glb>"""
import json,struct,sys,os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from skimage.measure import marching_cubes
import fast_simplification as fs
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../beasts'))
from beast import V,nrm,rx,ry,rz,align,noise,sm,cone,egg,smin,ball,spike,Glb
HERE=os.path.dirname(os.path.abspath(__file__))
def human(path):
    b=open(path,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); nodes=j['nodes']; jt=j['skins'][0]['joints']; par={}
    for i,x in enumerate(nodes):
        for c in x.get('children',[]): par[c]=i
    N=[nodes[i]['name'] for i in jt]; T={nodes[i]['name']:np.array(nodes[i].get('translation',[0,0,0]),float) for i in jt}; P={nodes[i]['name']:(nodes[par[i]]['name'] if par.get(i) in jt else None) for i in jt}
    return N,T,P
def heads(N,T,P):
    H={}
    def h(n):
        if n not in H: H[n]=T[n]+(h(P[n]) if P[n] else 0)
        return H[n]
    for n in N: h(n)
    return H
# 시트에서 찍은 자리(512 눈금). 왼쪽(그림 오른편)과 오른쪽 중 하나만 찍고 좌우는 같다고 본다. cx = 몸 가운데
SHEET={}
def load_sheet():
    f=os.path.join(HERE,'ref','sheets.json')
    if os.path.exists(f): SHEET.update(json.load(open(f)))
def mask(im,floor=512,feet=None,fw=27):   # 배경은 줄마다 양 끝 색에서 이어 구하고, 발목 아래의 매끈한 그림자는 뺀다
    H_,W_=im.shape[:2]; l=nd.uniform_filter1d(im[:,:24].mean(1),25,axis=0); r=nd.uniform_filter1d(im[:,-24:].mean(1),25,axis=0); u=np.linspace(0,1,W_)[None,:,None]; bg=l[:,None]*(1-u)+r[:,None]*u; d=np.abs(im-bg).max(2); sat=im.max(2)-im.min(2)-(bg.max(2)-bg.min(2)); fg=(d>30)|(sat>30)
    g=im.mean(2); ra=g/np.maximum(bg.mean(2),1); gr=nd.gaussian_gradient_magnitude(g,1.2); sh=(ra>.42)&(ra<1.02)&(sat<14)&(gr<5.5); sh[:max(0,int(floor)-26)]=False; sh=nd.binary_opening(sh,iterations=2)
    fg&=~sh; fg[int(floor)+5:]=False
    if feet:   # 두 발 사이 바닥 그림자
        xs=np.arange(W_); far=np.minimum(*[np.abs(xs-f) for f in feet]); fg[max(0,int(floor)-38):]&=(far<fw)[None]
    fg=nd.binary_opening(fg,iterations=1); fg=nd.binary_closing(fg,iterations=2); lb,n=nd.label(fg); fg=lb==1+np.argmax(nd.sum(fg,lb,range(1,n+1))); ho=nd.binary_fill_holes(fg)&~fg; hl,hn=nd.label(ho); sz=nd.sum(ho,hl,range(1,hn+1)) if hn else []; return fg|np.isin(hl,[i+1 for i,a in enumerate(sz) if (a<fg.size*.004 and d[hl==i+1].mean()>20) or(feet and abs(np.nonzero(hl==i+1)[1].mean()-sum(feet)/2)<46 and np.nonzero(hl==i+1)[0].mean()<330)])
def half(fg,p,d,mx=90):   # p 에서 ±d 로 몸이 끝나는 거리
    r=[]
    for s in(1,-1):
        k=0
        while k<mx:
            q=p+d*s*k; x,y=int(round(q[0])),int(round(q[1]))
            if not(0<=x<fg.shape[1] and 0<=y<fg.shape[0]) or not fg[y,x]: break
            k+=1
        r.append(k)
    return min(r),max(r)
def make(name,out,hum):
    s=SHEET[name]; I0=Image.open(f'{HERE}/ref/{name}.png').convert('RGB'); imF=np.array(I0.resize((1024,1024),Image.LANCZOS)).astype(float); im=np.array(I0.resize((512,512),Image.LANCZOS)).astype(float); L={k:np.array(v,float) for k,v in s['p'].items()}; cx=s['cx']; Ht=s['height']; sole=L['ankle'][1]+s.get('foot',22); fg=mask(im,sole,(L['ankle'][0],2*cx-L['ankle'][0]),s.get('footw',27)); DT=nd.distance_transform_edt(fg); mpp=Ht/(sole-L['top'][1])
    N,T,P=human(hum); H0=heads(N,T,P); ln=lambda a,b:np.linalg.norm(H0[a]-H0[b]); T={k:v.copy() for k,v in T.items()}
    px=lambda a,b:np.linalg.norm(L[a]-L[b])*mpp
    # 뼈 길이 맞추기
    leg1,leg2=px('hip','knee')/ln('thigh_l','calf_l'),px('knee','ankle')/ln('calf_l','foot_l'); arm1,arm2=px('shoulder','elbow')/ln('upperarm_l','lowerarm_l'),px('elbow','wrist')/ln('lowerarm_l','hand_l')
    hw=abs(L['hip'][0]-cx)*mpp/abs(H0['thigh_l'][0]); sw=abs(L['shoulder'][0]-cx)*mpp/abs(H0['upperarm_l'][0]); tor=(L['hip'][1]-L['shoulder'][1])*mpp/(H0['upperarm_l'][1]-H0['thigh_l'][1]); hand=px('wrist','tip')/ (ln('hand_l','middle_01_l')+ln('middle_01_l','middle_02_l')+ln('middle_02_l','middle_03_l')+.028); neck=max(.35,(L['shoulder'][1]-L['chin'][1])*mpp/.10)
    depth=(sw+hw)/2
    for n in N:
        t=T[n]
        if n.startswith(('calf','knee_h')): t*=leg1
        elif n.startswith(('foot','ankle_h')): t*=leg2
        elif n.startswith('ball'): t*=(leg1+hand)/2
        elif n.startswith(('lowerarm','elbow_h')): t*=arm1
        elif n.startswith(('hand','wrist_h','forearm_tw')): t*=arm2
        elif n.startswith(('index','middle','ring','pinky','thumb')): t*=hand
        elif n.startswith(('thigh','hip_h')): t*=np.array([hw,tor,1])
        elif n.startswith(('upperarm','shoulder_h')): t[0]*=(sw*H0['upperarm_l'][0]-.023*sw)/.165*1.; t[1]*=tor
        elif n.startswith('clavicle'): t*=np.array([sw,tor,depth])
        elif n.startswith('spine'): t*=np.array([1,tor,depth])
        elif n=='neck_01': t*=np.array([1,tor*.98,depth])
        elif n=='head': t*=np.array([1,neck,neck])
    fy=(sole-L['ankle'][1])*mpp; T['pelvis'][1]=0; H=heads(N,T,P); T['pelvis'][1]=fy-H['foot_l'][1]; H=heads(N,T,P)
    # 굵기 재기
    prim=[]; A=lambda f,b,k:prim.append((f,b,k)); fat=s.get('fat',1.); dp=s.get('depth',.80)
    CUR={}
    def limb(a,b,ja,jb,bone,n=5,i0=0.,i1=1.,mxr=None,k=.05,dz=1.):
        ax=nrm(L[b]-L[a]); pr=np.array([-ax[1],ax[0]]); rs=[]
        for t in np.linspace(i0,i1,n):   # 가장 가까운 살 한가운데의 반지름
            c_=L[a]*(1-t)+L[b]*t; y0_,x0_=int(c_[1]),int(c_[0]); w_=DT[max(0,y0_-9):y0_+10,max(0,x0_-9):x0_+10]; r=max(w_.max(),3.)*mpp*1.04; i_=np.unravel_index(np.argmax(w_),w_.shape); o_=((np.array([max(0,x0_-9)+i_[1],max(0,y0_-9)+i_[0]])-c_)@pr); CUR.setdefault((a,b),[]).append((t,o_,min(w_.max(),(mxr/mpp) if mxr else 99))); rs.append(min(r,mxr) if mxr else r)
        q=[ja*(1-t)+jb*t for t in np.linspace(i0,i1,n)]
        for i in range(n-1): A((lambda a_,b_,r0,r1:lambda p:cone(p,a_,b_,r0,r1))(q[i],q[i+1],rs[i]*fat,rs[i+1]*fat),bone,k)
        return rs
    M=lambda y:(sole-y)*mpp
    rows=np.linspace(L['shoulder'][1]+4,L['hip'][1]+6,9); chestw=None; tors=[]
    for y in rows:   # 몸통: 줄마다 폭을 재어 타원으로 쌓는다(팔이 붙어 있으면 어깨 폭으로 막는다)
        lo,hi=half(fg,np.array([cx,y]),np.array([1.,0]),200); w=min(lo,abs(L['shoulder'][0]-cx)*1.12)*mpp; tors.append((M(y),w))
    for i,(y,w) in enumerate(tors):
        t=i/(len(tors)-1); bn='spine_03' if t<.42 else('spine_02' if t<.60 else('spine_01' if t<.78 else 'pelvis')); z=np.interp(y,[H['pelvis'][1],H['spine_02'][1],H['neck_01'][1]],[H['pelvis'][2]+.01,H['spine_02'][2]+.03*depth,H['spine_03'][2]+.02*depth]); d=w*dp*np.interp(t,[0,.3,.7,1],[.74,.86,s.get('belly',.86),.86]); hh=(tors[0][0]-tors[-1][0])/(len(tors)-1)
        A((lambda c,r:lambda p:egg(p,c,r))(V(0,y,z+(s.get('belly',.86)-.86)*w*.5*np.exp(-((t-.68)/.2)**2)),V(w*.985*fat,hh*1.75,d*fat)),bn,.05)
    for sd,x in(('l',1),('r',-1)):
        g=lambda n:H[n+'_'+sd]
        sh=g('upperarm'); r=limb('shoulder','elbow',sh,g('lowerarm'),'upperarm_'+sd,5,.12,1.,mxr=s['arm']*1.1*mpp if s.get('arm') else None,k=.07); A((lambda c,q:lambda p:egg(p,c,q))(sh+V(-.01*x,.0,0),V(1,1.05,1)*r[0]*1.10),'upperarm_'+sd,.08); A((lambda a_,b_,q:lambda p:cone(p,a_,b_,q,q*.9))(H['clavicle_'+sd]+V(.03*x,-.02,-.02),sh,r[0]*.80),'clavicle_'+sd,.08)
        limb('elbow','wrist',g('lowerarm'),g('hand'),'lowerarm_'+sd,5,0,1.,mxr=s['arm']*mpp if s.get('arm') else None,k=.03)
        if s.get('sleeve'): q_=s['sleeve']*Ht; e0,w0=g('lowerarm'),g('hand'); A((lambda a_,b_:lambda p:cone(p*V(1,1,1.7),a_*V(1,1,1.7),b_*V(1,1,1.7),q_*.42,q_*.50))(e0+V(0,-q_*.35,0),e0*.12+w0*.88+V(0,-q_*.95,0)),'lowerarm_'+sd,.05)
        wr=half(fg,L['wrist'],nrm(np.array([-(L['tip']-L['wrist'])[1],(L['tip']-L['wrist'])[0]])))[0]*mpp; pm=[g(f+'_01') for f in('index','middle','ring','pinky')]; fr=.0125*hand*s.get('finger',1.25)
        for q in pm: A((lambda a_,b_:lambda p:cone(p,a_,b_,wr*.62,fr*1.5))(g('hand')*.8+q*.2,q),'hand_'+sd,.02)
        for f in('index','middle','ring','pinky','thumb'):
            a_,b_,c_=g(f+'_01'),g(f+'_02'),g(f+'_03'); e_=c_+(c_-b_)*1.05; r0=fr*(1.18 if f=='thumb' else(.86 if f=='pinky' else 1))
            if f=='thumb': A((lambda a__,b__:lambda p:cone(p,a__,b__,fr*1.7,fr*1.4))(g('hand')*.6+a_*.4,a_),'hand_'+sd,.02)
            for (u,w_,bn,r1,r2) in((a_,b_,f+'_01_',1.12,1.),(b_,c_,f+'_02_',1.,.92),(c_,e_,f+'_03_',.92,.74)): A((lambda u_,w__,q1,q2:lambda p:cone(p,u_,w__,q1,q2))(u,w_,r0*r1,r0*r2),bn+sd,.006)
        lim=(abs(L['hip'][0]-cx)+6)*mpp*1.25
        limb('hip','knee',g('thigh')+V(0,-.02,0),g('calf'),'thigh_'+sd,5,.10,1.,mxr=s['thigh']*mpp if s.get('thigh') else lim,k=.05); limb('knee','ankle',g('calf'),g('foot'),'calf_'+sd,6,0,1.,mxr=s['calf']*mpp if s.get('calf') else lim,k=.035)
        fw=max(half(fg,L['ankle']+np.array([0,s.get('foot',22)*.6]),np.array([1.,0]))[0]*mpp*.9,.035); fw=min(fw,s['footr']*mpp) if s.get('footr') else fw; f0,b0=g('foot'),g('ball'); lg=b0-f0; toe=b0+V(0,-.002,abs(lg[2])*.75); A((lambda a_,b_,q:lambda p:cone(p,a_,b_,q*1.05,q*1.12))(f0+V(0,-fy*.35,-fw*.5),b0+V(0,fw*.15,0),fw),'foot_'+sd,.03); A((lambda a_,b_,q:lambda p:cone(p,a_,b_,q*1.05,q*.80))(b0+V(0,fw*.10,0),toe+V(0,-fw*.05,0),fw),'ball_'+sd,.02)
        if s.get('ear'):
            e=s['ear']; E0=np.array([H['head'][0]+x*abs(L['ear'][0]-cx)*mpp*.82,M(L['ear'][1]),H['head'][2]-.01]); E1=np.array([x*abs(L['eartip'][0]-cx)*mpp,M(L['eartip'][1]),H['head'][2]-.05]); A((lambda a_,b_,q:lambda p:cone(p*V(1,1,2.2),a_*V(1,1,2.2),b_*V(1,1,2.2),q,q*.35))(E0,E1,e*Ht),'head',.015)
    # 목·머리: 줄마다 폭
    A((lambda a_,b_,q:lambda p:cone(p,a_,b_,q*1.12,q))(H['neck_01']+V(0,-.03,-.01),H['head']+V(0,.02,.0),min(max(half(fg,np.array([cx,(L['chin'][1]*.5+L['shoulder'][1]*.5)]),np.array([1.,0]))[0]*mpp*.80,.045),s.get('neckw',s.get('headw',40)*.66)*mpp)),'neck_01',.05)
    hy=np.linspace(L['chin'][1]-2,L['crown'][1]+3,8); hh=(M(hy[-1])-M(hy[0]))/7; HW=[min(half(fg,np.array([cx,y]),np.array([1.,0]),120)[0],s.get('headw',999))*mpp for y in hy]; HW=[min(w,max(HW[2:6])*(1 if s.get('boxy') else q)) for w,q in zip(HW,(1,1,1,1,1,.97,.84,.56))]; hz=H['head'][2]+.022*(M(L['crown'][1])-M(L['chin'][1]))/.24; HS=(M(L['crown'][1])-M(L['chin'][1]))
    for i,(y,w) in enumerate(zip(hy,HW)):
        t=i/7; d=HS*np.interp(t,[0,.2,.5,.8,1],[.26,.36,.43,.42,.28]); zc=hz+HS*np.interp(t,[0,.2,.5,1],[.13,.09,.03,-.03]); A((lambda c,r:lambda p:egg(p,c,r))(V(0,M(y),zc),V(w*.97,hh*1.6,d)),'head',.03*HS/.24)
    if s.get('brim'): bq=s['brim']; A((lambda c_,r_:lambda p:egg(p,c_,r_))(V(0,M(bq[0]),hz+.02*HS),V(bq[1]*mpp,bq[2]*mpp,bq[1]*mpp*1.08)),'head',.008)   # 투구 챙
    fc=lambda t,z:V(0,M(L['chin'][1])+HS*t,hz+HS*z)   # 얼굴 앞면 자리: t 턱0~정수리1
    for q in s.get('face',[]): A((lambda a_,b_,q1,q2:lambda p:cone(p,a_,b_,q1,q2))(fc(q[0],q[1])+V(q[6]*HS if len(q)>6 else 0,0,0),fc(q[2],q[3])+V(q[7]*HS if len(q)>7 else 0,0,0),q[4]*HS,q[5]*HS),'head',.02*HS/.24)
    # 표면
    P_=np.array(list(H.values())); lo=np.array([P_[:,0].min()-.16*Ht/1.8,-.02,P_[:,2].min()-.30*Ht/1.8*fat]); hi=np.array([-lo[0],Ht*1.09,P_[:,2].max()+.30*Ht/1.8*fat]); st=.0085*Ht/1.8; dim=np.ceil((hi-lo)/st).astype(int); lo[0]=-st*int(dim[0]/2); g=np.stack(np.meshgrid(*[lo[i]+np.arange(dim[i])*st for i in range(3)],indexing='ij'),-1).reshape(-1,3); hv=g[:,0]>=-st*1.01; q=g[hv]
    def dist(p,only=None):
        F=None
        for f,b,k in prim: d=f(p); F=d if F is None else smin(F,d,k*Ht/1.8)
        return F
    full=np.full(len(g),9.); full[hv]=dist(q); vol=full.reshape(dim); c=int(round(-lo[0]/st))
    for i in range(c): vol[c-1-i]=vol[c+1+i] if c+1+i<dim[0] else 9.
    v,t,_,_=marching_cubes(vol,0.); v=v*st+lo; v,t=fs.simplify(v.astype('f4'),t.astype('u4'),target_count=s.get('tris',13000)); v=v.astype(float); t=t.astype(int); e=1.5e-3
    n=nrm(np.stack([dist(v+d)-dist(v-d) for d in np.eye(3)*e],1)); a=v[t]; fcn=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])
    if (fcn*n[t[:,0]]).sum()<0: t=t[:,::-1]
    # 뼈 무게
    B={x:i for i,x in enumerate(N)}; W=np.zeros((len(v),len(N))); sc=Ht/1.8
    for f,b,k in prim:
        fine=b[:5] in('index','middl','ring_','pinky','thumb'); W[:,B[b]]=np.maximum(W[:,B[b]],np.exp(-np.maximum(f(v)+(.004 if fine else .014)*sc,0)/((.006 if fine else .022)*sc)))
    for x in N:
        if x.endswith('_l'): W[:,B[x]]*=sm(-.015*sc,.02*sc,v[:,0])
        if x.endswith('_r'): W[:,B[x]]*=sm(-.015*sc,.02*sc,-v[:,0])
    W=W**1.4; W/=np.maximum(W.sum(1,keepdims=True),1e-9); base=[x for x in N if '_h_' not in x and '_tw_' not in x]
    sys.path.insert(0,os.path.join(HERE,'../people')); 
    import joints; bi=[B[x] for x in base]; W2=joints.weights(W[:,bi],v,{x:i for i,x in enumerate(base)},H); W=np.zeros((len(v),len(N)))
    for i,x in enumerate(base+joints.HELP): W[:,B[x]]=W2[:,i]
    # 그림 자리: 뼈마다 그림 속 뼈 위치로 옮겨 놓고 무게로 섞는다
    S2=np.zeros((len(v),2)); ww=np.zeros(len(v)); sx=np.where(v[:,0]>=0,1,-1); av=np.abs(v[:,0]); sideL=1 if L['shoulder'][0]>cx else -1
    chain={'upperarm':('shoulder','elbow','upperarm','lowerarm'),'lowerarm':('elbow','wrist','lowerarm','hand'),'hand':('wrist','tip','hand','middle_03'),'thigh':('hip','knee','thigh','calf'),'calf':('knee','ankle','calf','foot')}
    def fold(th): a_=np.abs(th); a_=np.where(a_>np.pi/2,np.pi-a_,a_); b_=sm(.70,1.571,a_); return np.sign(th)*(np.sin(a_)*(1-b_)+a_*2/np.pi*b_)*.94
    trunk=sum(W[:,B[x]] for x in N if x.split('_')[0] in('pelvis','spine','neck','head','clavicle')); bn_=np.clip((v[:,1]/(Ht/44)).astype(int),0,47); aw=np.zeros(48); bw=np.zeros(48); zc_=np.zeros(48)
    for i in range(48):
        q=(bn_==i)&(trunk>.6)
        if q.sum()>5: aw[i]=np.percentile(av[q],98); z1,z0=np.percentile(v[q,2],98),np.percentile(v[q,2],2); bw[i]=(z1-z0)/2; zc_[i]=(z1+z0)/2
    ok=np.nonzero(aw)[0]; yc=(np.arange(48)+.5)*Ht/44; g_=lambda q:np.interp(v[:,1],yc[ok],q[ok]); aw,bw,zc_=g_(aw),g_(bw),g_(zc_)
    xf=aw*np.abs(fold(np.arctan2(av/aw,(v[:,2]-zc_)/bw)))*np.minimum(1,np.hypot(av/aw,(v[:,2]-zc_)/bw)); flat=np.stack([cx+sideL*xf/mpp,sole-v[:,1]/mpp],1); grp={k:np.zeros(len(v)) for k in list(chain)+['flat','feet']}
    for x in N:
        b=x.split('_')[0]; w=W[:,B[x]]; k={'elbow':'lowerarm','wrist':'hand','forearm':'lowerarm','shoulder':'upperarm','knee':'calf','hip':'thigh','ankle':'calf','index':'hand','middle':'hand','ring':'hand','pinky':'hand','thumb':'hand'}.get(b,b); grp['feet' if b in('foot','ball') else(k if k in chain else 'flat')]+=w
    S2+=flat*grp['flat'][:,None]; fz=np.clip((v[:,2]-H['foot_l'][2])/(H['ball_l'][2]-H['foot_l'][2]+1e-6),0,1.6); S2+=np.stack([L['ankle'][0]+sideL*np.clip((av-H['foot_l'][0])/mpp,-14,14)*.8,np.maximum(sole-5-v[:,1]/mpp*.72-(1-np.minimum(fz,1))*7,L['ankle'][1]-6)],1)*grp['feet'][:,None]
    for k,(a_,b_,ja,jb) in chain.items():
        p0,p1=H[ja+'_l'],H[jb+'_l']; ax=p1-p0; l=np.linalg.norm(ax); ax/=l; r=np.stack([av,v[:,1],v[:,2]],1)-p0; u=r@ax/l; view=V(0,0,1.) if k in('thigh','calf') else nrm(V(0,.35,1.)-ax*(V(0,.35,1.)@ax)); sd=np.cross(view,ax); w_=r@nrm(sd); dd_=r@view; w_=np.hypot(w_,dd_)*fold(np.arctan2(w_,dd_)); D=L[b_]-L[a_]; Dn=nrm(D); pr=np.array([-Dn[1],Dn[0]]); pr=pr if (pr[0]*sideL)*np.sign(sd[0] if abs(sd[0])>.05 else -sd[1])>0 else -pr; C_=np.array(sorted(set(CUR[(a_,b_)]))) if (a_,b_) in CUR else None
        if C_ is not None: p_=np.array([-(D/np.linalg.norm(D))[1],(D/np.linalg.norm(D))[0]]); of=np.interp(u,C_[:,0],C_[:,1]*(p_@pr)); rm=np.interp(u,C_[:,0],C_[:,2]); w_=np.clip(w_/mpp,-rm*.93,rm*.93)+of
        else: w_=w_/mpp
        S2+=(L[a_]+u[:,None]*D+w_[:,None]*pr)*grp[k][:,None]
    hdw=W[:,B['head']]; hu=s.get('headuv'); S2[:,0]=np.where((hdw>.5)&(hu is not None),cx+np.clip(S2[:,0]-cx,-(hu or 0),(hu or 0)),S2[:,0]); bk=np.clip(hdw+W[:,B['neck_01']]*sm(M(L['shoulder'][1]),M(L['chin'][1]),v[:,1]),0,1)*sm(.12,-.35,n[:,2]); yk=L['crown'][1]+5+(S2[:,1]-L['crown'][1])*.22; S2[:,1]=S2[:,1]*(1-bk)+yk*bk; S2[:,0]=cx+(S2[:,0]-cx)*(1-.25*bk)   # 뒤통수에는 얼굴 대신 정수리 쪽 그림
    uv=S2/512.
    nz=n[:,2]; fur=np.zeros(len(v)); face_y=(v[:,1]-M(L['chin'][1]))/HS
    if s.get('fur'):
        fl=s['fur']; fur=np.full(len(v),fl.get('body',.03)); z=W[:,[B[x] for x in N if x.split('_')[0] in('hand','index','middle','ring','pinky','thumb','foot','ball')]].sum(1); fur=fur*(1-z); hd=W[:,B['head']]; fr_=hd*sm(-.1,.35,nz); fur=fur*(1-hd)+(fl.get('head',.03)*(1-fr_)+fl.get('face',.006)*fr_)*hd
        for y0,y1,l_ in fl.get('cloth',[]): k=sm(M(y1)-.03,M(y1)+.02,v[:,1])*sm(M(y0)+.03,M(y0)-.02,v[:,1])*grp['flat']; fur=fur*(1-k)+l_*k
    comb=np.tile(V(0,-1,-.15),(len(v),1)); comb=nrm(comb-(comb*n).sum(1,keepdims=True)*n)
    if s.get('skirt'):   # 앞치마·찢긴 치마: [줄 y, 반폭] 목록대로 통을 세우고, 그림 바깥으로 나간 조각은 잘라 해진 단을 만든다
        q=np.array(s['skirt'],float); nr,na=26,72; yy=np.linspace(q[0,0],q[-1,0],nr); ww_=np.interp(yy,q[:,0],q[:,1]); th=np.linspace(0,2*np.pi,na+1); Y,TH=np.meshgrid(yy,th,indexing='ij'); R=np.repeat(ww_[:,None],na+1,1)*mpp*1.10; u_=(Y-yy[0])/(yy[-1]-yy[0]); fold=1+.045*u_*np.sin(TH*9+1.3)+.03*u_*np.sin(TH*5+.4); px_=np.sin(TH)*R*fold; pz_=np.cos(TH)*np.maximum(R*s.get('skirtz',.86),.0)*fold+H['pelvis'][2]+.01; sv=np.stack([px_,M(Y),pz_],-1).reshape(-1,3); ix_=lambda i,k:i*(na+1)+k
        st_=np.array([[a_,b_,c_] for i in range(nr-1) for k in range(na) for a_,b_,c_ in((ix_(i,k),ix_(i+1,k),ix_(i+1,k+1)),(ix_(i,k),ix_(i+1,k+1),ix_(i,k+1)))]); suv=np.stack([cx+(sv[:,0]/mpp)*.88,sole-sv[:,1]/mpp],1)
        rg=s.get('rag',0); cut=yy[-1]-rg*(.5+.5*np.sin(TH*3.1+.7))*(.6+.4*np.sin(TH*11)) if rg else np.full_like(TH,1e9); keep=(suv[:,1]<=cut.reshape(-1)); st_=st_[keep[st_].all(1)]
        fn=nrm(np.cross(sv[st_[:,1]]-sv[st_[:,0]],sv[st_[:,2]]-sv[st_[:,0]])); sn=np.zeros_like(sv); [np.add.at(sn,st_[:,i],fn) for i in range(3)]; sn=nrm(sn+1e-9)
        for i in range(nr): m_=(sn[ix_(i,0)]+sn[ix_(i,na)]); sn[ix_(i,0)]=sn[ix_(i,na)]=nrm(m_+1e-9)
        if (sn[:,0]*sv[:,0]).sum()<0: sn=-sn; st_=st_[:,::-1]
        sw_=np.zeros((len(sv),len(N))); uu=u_.reshape(-1); lx=sm(-.55,.55,sv[:,0]/np.maximum(R.reshape(-1),1e-6)); leg=np.clip(uu*1.25,0,.80); sw_[:,B['pelvis']]=1-leg; sw_[:,B['thigh_l']]=leg*lx; sw_[:,B['thigh_r']]=leg*(1-lx)
        k0=len(v); inn=sv-sn*.006; v=np.concatenate([v,sv,inn]); t=np.concatenate([t,st_+k0,st_[:,::-1]+k0+len(sv)]); n=np.concatenate([n,sn,-sn]); W=np.concatenate([W,sw_,sw_]); uv=np.concatenate([uv,suv/512.,suv/512.]); z0=np.zeros(len(sv)); fur=np.concatenate([fur,z0,z0]); comb=np.concatenate([comb,np.tile(V(0,-1,0),(2*len(sv),1))])
    parts={'body':(v,t,n,W,uv,fur,comb,np.ones((len(v),3)))}
    # 딸린 것: 눈·뿔·엄니·발톱
    ex=[]
    def add(g_,col,bone):
        p,t_,n_=g_; a=p[t_]; f=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); t_=t_[:,::-1] if (f*n_[t_[:,0]]).sum()<0 else t_; w=np.zeros((len(p),len(N))); w[:,B[bone]]=1; ex.append((p,t_,n_,w,np.tile(V(*col),(len(p),1)) if np.ndim(col)==1 else col))
    ge=np.linspace(0,.6*HS,400)
    def surf(x,y): d=dist(np.stack([0*ge+x,0*ge+y,hz+ge],1)); i=np.where(d<0)[0]; return hz+(ge[i[-1]] if len(i) else 0)
    for ex_,ey_,er,ic in s.get('eyes',[]):
        for x in((1,-1) if ex_ else (1,)):
            X=x*abs(ex_)*mpp; Y=M(ey_); R_=er*mpp; c=V(X,Y,surf(X,Y)-R_*.62); g_=ball(c,V(1,1,1)*R_,nu=14,nv=20); k=g_[2]@nrm(V(.10*x if ex_ else 0,-.02,1)); add(g_,np.where((k>.93)[:,None],V(.004,.004,.005),np.where((k>.70)[:,None],V(*ic),V(.42,.36,.28))),'head')
    for h_ in s.get('horns',[]):   # [x,y,z뒤, 끝x,끝y,끝z, 굵기, 휨x,휨y,휨z, 색]
        for x in(1,-1): m_=V(x,1,1); a_=V(h_[0],h_[1],h_[2]); b_=V(h_[3],h_[4],h_[5]); o=V(0,M(L['chin'][1]),hz); add(spike(o+a_*HS*m_,o+b_*HS*m_,h_[6]*HS,seg=12,bend=V(*h_[7:10])*HS*m_),h_[10],'head')
    if s.get('claws'):
        for sd in 'lr':
            for f in('index','middle','ring','pinky','thumb'): b_,c_=H[f+'_02_'+sd],H[f+'_03_'+sd]; d=nrm(c_-b_); e_=c_+(c_-b_)*.95; add(spike(e_,e_+d*.030*hand*s['claws']+V(0,-.004,0),.0095*hand,bend=V(0,.004,.004)),(.06,.05,.045),f+'_03_'+sd)
    if ex:
        off=np.cumsum([0]+[len(x[0]) for x in ex[:-1]]); parts['bits']=(np.concatenate([x[0] for x in ex]),np.concatenate([x[1]+o for x,o in zip(ex,off)]),np.concatenate([x[2] for x in ex]),np.concatenate([x[3] for x in ex]),np.zeros((off[-1]+len(ex[-1][0]),2)),np.zeros(off[-1]+len(ex[-1][0])),np.tile(V(0,-1,0),(off[-1]+len(ex[-1][0]),1)),np.concatenate([x[4] for x in ex]))
    # 쓰기
    g=Glb(); j=g.j; j['nodes'].append({'name':'human','children':[1]})
    for x in N: j['nodes'].append({'name':x,'translation':T[x].tolist()})
    for x in N:
        c=[B[y]+1 for y in N if P[y]==x]
        if c: j['nodes'][B[x]+1]['children']=c
    ib=np.tile(np.eye(4),(len(N),1,1))
    for x in N: ib[B[x],3,:3]=-H[x]
    j['skins'].append({'joints':[i+1 for i in range(len(N))],'skeleton':1,'inverseBindMatrices':g.acc(ib.reshape(-1,16).astype('<f4'),'MAT4',5126)}); del j['animations']
    for nm,(p,t_,n_,w_,uv_,l_,cb,col) in parts.items():
        top=np.argsort(-w_,1)[:,:4]; w=np.take_along_axis(w_,top,1); w/=np.maximum(w.sum(1,keepdims=True),1e-9); top=np.where(w>0,top,0); f=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962); at={'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':f(n_,'VEC3'),'TANGENT':f(np.concatenate([cb,np.ones((len(p),1))],1),'VEC4'),'TEXCOORD_0':f(uv_,'VEC2'),'TEXCOORD_1':f(np.stack([l_,n_[:,2]],1),'VEC2'),'TEXCOORD_2':f(p[:,:2],'VEC2'),'TEXCOORD_3':f(np.stack([p[:,2],l_],1),'VEC2'),'COLOR_0':f(np.concatenate([col,np.ones((len(p),1))],1),'VEC4'),'JOINTS_0':g.acc(np.ascontiguousarray(top.astype('u1')),'VEC4',5121,tgt=34962),'WEIGHTS_0':f(w,'VEC4')}
        j['materials'].append({'name':nm}); j['meshes'].append({'name':nm,'primitives':[{'attributes':at,'indices':g.acc(np.ascontiguousarray(t_).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(j['materials'])-1}]}); j['nodes'].append({'name':nm,'mesh':len(j['meshes'])-1,'skin':0}); j['nodes'][0]['children'].append(len(j['nodes'])-1)
    os.makedirs(out,exist_ok=True); g.save(f'{out}/{name}.glb'); ef=nd.binary_erosion(fg,iterations=2); ix=nd.distance_transform_edt(~ef,return_distances=False,return_indices=True); ix=np.stack([np.kron(q*2,np.ones((2,2),int))+np.tile(o,(512,512)) for q,o in zip(ix,(np.array([[0,0],[1,1]]),np.array([[0,1],[0,1]])))]); Image.fromarray(imF[ix[0],ix[1]].clip(0,255).astype('u1')).save(f'{out}/{name}_skin.jpg',quality=88)
    jf=out+'/ogres.json'; d=json.load(open(jf)) if os.path.exists(jf) else {}; d[name]={'motion':round(T['pelvis'][1]/.939,3),'height':Ht,'arm':round((arm1+arm2)/2,3),'fur':bool(s.get('fur')),'hand':round(float(hand),2),'gain':s.get('gain',1.0),'arms':s.get('arms','warhammer'),'back':s.get('back',[.5,.4]),'headtop':round(M(L['crown'][1]),3)}; json.dump(d,open(jf,'w'),indent=1,ensure_ascii=False); print(name,len(t),'세모',os.path.getsize(f'{out}/{name}.glb')//1024,'KB',{k:round(float(x),2) for k,x in dict(leg1=leg1,leg2=leg2,arm1=arm1,arm2=arm2,sw=sw,hw=hw,tor=tor,hand=hand,neck=neck).items()})
if __name__=='__main__':
    load_sheet()
    for x in (SHEET if sys.argv[1]=='all' else sys.argv[1].split(',')): make(x,sys.argv[2],sys.argv[3])

"""싸움 동작 조립: 사람이 만든 CC0 동작(ual.py)을 타격 조각으로 잘라 무기별 10연타·막기·맞기·넘어짐·구르기로 잇는다.
 몸의 힘(발 딛기 → 골반 → 가슴 → 칼)은 원본 동작 그대로 두고, 손목·팔꿈치만 우리 무기 쥐는 법으로 다시 푼다. 디딘 발은 땅에 붙인다."""
from stance import *
import ual
FPS=60
C1,HV,AT,DS='Sword_Regular_Combo','Sword_Heavy_Combo','Sword_Attack','Sword_Dash'
# 조각: (동작, 시작, 닿는 때, 끝, 칼끝을 앞으로 겨누기 0~1)
SEG={'A':(C1,.04,.23,.46,0),'B':(C1,.46,.72,.96,0),'C':(C1,.96,1.53,1.86,0),'H1':(HV,.17,.47,.66,0),'H2':(HV,.68,1.15,1.36,0),'H3':(HV,1.42,1.80,2.02,0),'H4':(HV,2.10,2.62,3.00,0),'T':(AT,.10,.38,.70,0),'D':(DS,.06,.30,.62,0),
 'K':('Melee_Hook',.02,.26,.46,1),'P':('Punch_Cross',.02,.30,.62,1),'J':('Melee_Hook',.05,.26,.44,.0),'SD':('Shield_Dash',.0,.10,.50,0),'X':('TreeChopping_Loop',.0,.13,.42,0)}
SEQ={'blade':('A B H1 H2 K T D H3 C H4',1.0),'katana':('T B A H3 D H2 H1 K C H4',1.04),'heavy':('X H1 H2 T H3 A C D H1 H4',.86),'shield':('A SD B T J H1 SD H2 C H4',1.0),'dagger':('P K A B P J D K T C',1.22),'pole':('K H1 K H2 T K D H3 K H4',.98)}
TWO={'katana':-.13,'heavy':-.12,'pole':.36}   # 왼손이 함께 쥐는 자리(자루 따라 m)
def ts(a,b,w):   # b 는 이어지는 자료: 마지막 장 기준으로 가까운 쪽을 고르고 끝까지 지킨다
    """고른 빠르기로 도는 진짜 구면 보간"""
    b=cont(b); b=b*(1 if (a[-1]*b[-1]).sum()>=0 else -1); d=np.clip((a*b).sum(-1,keepdims=True),-1,1); o=np.arccos(d); s_=np.sin(o); k=s_<1e-4; s_=np.where(k,1,s_); return nrm(np.where(k,a*(1-w)+b*w,(np.sin((1-w)*o)*a+np.sin(w*o)*b)/s_))
sm3=lambda x:x*x*(3-2*x)
_c={}
def src(nm,rig):
    k=(nm,id(rig))
    if k not in _c: _c[k]=ual.retarget(nm,rig,FPS)
    return _c[k]
def feet_y(rig,Q,root,t): P=fk(rig,Q,root,t)[1]; return min(P['foot_l'][1]-rig['head']['foot_l'][1],P['ball_l'][1]-rig['head']['ball_l'][1],P['foot_r'][1]-rig['head']['foot_r'][1],P['ball_r'][1]-rig['head']['ball_r'][1])
def cut(rig,nm,a,b,rate=1.):
    """조각 → 장마다 {뼈:회전}, 골반, 나아간 거리(0부터)"""
    Q,root,tv,L,_=src(nm,rig); n=max(2,int(round((b-a)/rate*FPS))+1); x=np.clip(np.linspace(a,b,n)*FPS,0,len(root)-1); i=np.minimum(x.astype(int),len(root)-2); u=(x-i)[:,None]
    q={k:cont(slerp(v[i],v[i+1],u)) for k,v in Q.items()}; r=root[i]*(1-u)+root[i+1]*u; t=tv[i]*(1-u)+tv[i+1]*u; return q,r,t-t[0]
def join(parts,mix=.09):
    """이어 붙이기: 앞 조각 끝 자세에서 mix 초에 걸쳐 녹아든다. 반환 Q,root,tv,[조각 시작 장]"""
    Q,R,T=[ {k:v.copy() for k,v in parts[0][0].items()},parts[0][1].copy(),parts[0][2].copy()]; st=[0]
    for q,r,t in parts[1:]:
        an=max(2*np.arccos(np.clip(abs((Q[k][-1]*q[k][min(6,len(r)-1)]).sum()),0,1)) for k in Q if k[:4] in('uppe','thig','pelv','spin','calf')); m=min(max(int(mix*FPS),int(an/13.*FPS)),max(2,int(len(r)*.42)),15); st.append(len(R)); w=sm3(np.linspace(0,1,m+2)[1:-1])[:,None]; q={k:v.copy() for k,v in q.items()}; r=r.copy()
        # 앞 동작의 속도를 이어 받아 뚝 끊기지 않게
        for k in q:
            e=Q[k][-1]; f=slerp(Q[k][-2:-1],Q[k][-1:],np.array([[1.]]))[0]; q[k][:m]=ts(np.tile(e,(m,1)),q[k][:m],w)
        r[:m]=R[-1]*(1-w)+r[:m]*w
        for k in Q: Q[k]=cont(np.concatenate([Q[k],q[k]]))
        R=np.concatenate([R,r]); T=np.concatenate([T,t+T[-1]])
    return Q,R,T,st
def ground(rig,Q,root,air=None):
    """가장 낮은 발이 땅에 닿게(뛰는 구간은 그대로)"""
    N=len(root); lo=np.array([feet_y(rig,Q,root,t) for t in range(N)]); k=np.where(lo<.10,lo,np.maximum(0,.10-(lo-.10)*.5)) if air is None else lo*(1-air); k=np.convolve(np.pad(k,4,'edge'),np.ones(9)/9,'valid'); r=root.copy(); r[:,1]-=k; return r
def plantf(rig,Q,root,tv,f):
    """전진 거리를 f 배로 줄이되, 디딘 발은 땅에 붙어 있게 다리를 다시 푼다. 반환 Q, 줄인 tv"""
    p=Pose(rig); H=rig['head']; N=len(root); F=[fk(rig,Q,root,t) for t in range(N)]; out={k:v.copy() for k,v in Q.items()}; ntv=tv*f; off={}
    for sd in 'lr':
        b=np.array([F[t][1]['ball_'+sd]+tv[t] for t in range(N)]); an=np.array([F[t][1]['foot_'+sd] for t in range(N)]); hb=np.minimum(b[:,1]-H['ball_'+sd][1],an[:,1]-H['foot_'+sd][1]); v=np.linalg.norm(np.gradient(b[:,[0,2]],axis=0),axis=1)*FPS; pl=(hb<.05)&(v<.9)
        # 잠깐 끊긴 곳 메우기
        for t in range(1,N-1):
            if not pl[t] and pl[max(0,t-3):t].any() and pl[t+1:t+4].any(): pl[t]=True
        S=np.full((N,3),np.nan); L_=np.full((N,3),np.nan); i=0
        while i<N:
            if pl[i]:
                j=i
                while j+1<N and pl[j+1]: j+=1
                S[i:j+1]=tv[i:j+1].mean(0); L_[i:j+1]=b[i:j+1].mean(0); i=j+1
            else: i+=1
        ok=~np.isnan(S[:,0])
        if not ok.any(): S[:]=tv; L_=b.copy()
        else:
            ix=np.where(ok)[0]
            for c in range(3): S[:,c]=np.interp(np.arange(N),ix,S[ix,c])
            for t in np.where(~ok)[0]:
                k=np.searchsorted(ix,t); a=ix[max(0,k-1)]; e=ix[min(k,len(ix)-1)]; u=0 if e==a else sm3((t-a)/(e-a)); S[t]=S[a]*(1-u)+S[e]*u
            if ix[0]>0: S[:ix[0]]=S[ix[0]]+(tv[:ix[0]]-tv[ix[0]])
            if ix[-1]<N-1: S[ix[-1]:]=S[ix[-1]]+(tv[ix[-1]:]-tv[ix[-1]])
        # 디딘 동안 발 자리는 한 점, 앞뒤 5장으로 스며든다
        d=np.where(ok[:,None],np.nan_to_num(L_)-b,0); d[:,1]=0; w=np.convolve(np.pad(ok.astype(float),4,'edge'),np.hanning(11)[1:-1]/np.hanning(11).sum(),'valid')[:,None]; dd=d.copy(); ix=np.where(ok)[0]
        if len(ix):
            for c in(0,2): dd[:,c]=np.interp(np.arange(N),ix,d[ix,c])
        off[sd]=(1-f)*(tv-S)+dd*w
        off[sd][:,1]=0
    for t in range(N):
        G,P=F[t]
        for sd in 'lr':
            t_,ca,fo=['%s_%s'%(n,sd) for n in ('thigh','calf','foot')]; an=P[fo]+off[sd][t]; hip=P[t_]; bl=G[fo]@(H['ball_'+sd]-H[fo]); an[1]=max(an[1],H[fo][1]-.004,H['ball_'+sd][1]-.004-bl[1]); ax=nrm(P[fo]-hip); kv=(P[ca]-hip)-ax*((P[ca]-hip)@ax); x0=G[t_][:,0]-ax*(G[t_][:,0]@ax); pole=nrm(np.cross(nrm(x0),-ax))*.03+kv; B=between(ax,nrm(an-hip)); kn,ft=ik(hip,*p.ll[sd],an,nrm(B@pole)); Gp=G['pelvis']
            Gt=between(P[ca]-hip,kn-hip)@G[t_]; Gc=between(P[fo]-P[ca],ft-kn)@G[ca]; out[t_][t]=q_of(Gp.T@Gt); out[ca][t]=q_of(Gt.T@Gc); out[fo][t]=q_of(Gc.T@G[fo])
    return {k:cont(v) for k,v in out.items()},ntv
def arms(rig,Q,root,aim=None,two=None,left=None,R=None):
    """팔을 우리 손 쥐는 법으로 다시 푼다. aim[t]=앞으로 겨누는 정도, two=왼손 쥐는 자리, left(t,G,P)→왼손 자리 바꿈, R(t,G,P)→(오른손 자리, 자루 방향, 세기)"""
    p=Pose(rig); p.mem={}; N=len(root); out={k:v.copy() for k,v in Q.items()}; W=0.; last=None
    for t in range(N):
        G,P=fk(rig,Q,root,t); G={k:v.copy() for k,v in G.items()}; tw=p.K
        def pole(sd): s,e,h=P['upperarm_'+sd],P['lowerarm_'+sd],P['hand_'+sd]; u=nrm(h-s); q=e-s-u*((e-s)@u); return q+nrm(np.array([.6 if sd=='l' else -.6,-.7,-.4]))*.03
        ax=G['hand_r']@p.K['r'][:,0]; d=G['hand_r']@p.K['r'][:,1]; tg=P['hand_r'].copy()
        if R is not None: a,b,w=R(t,G,P); tg=tg*(1-w)+a*w; d=nrm(d*(1-w)+b*w)
        if aim is not None and aim[t]>.001:
            sh=P['upperarm_r']; go=nrm(np.array([(P['head'][0]*.6-sh[0])*.25,-.05,1.])); d=nrm(d*(1-aim[t])+go*aim[t]); far=sh+nrm(tg-sh)*min(np.linalg.norm(tg-sh),sum(p.la['r'])*.97); tg=far
        fa=nrm(tg-P['lowerarm_r']); c=d@fa
        ax2=fa-d*c; ax=nrm(ax-d*(ax@d)); m=np.linalg.norm(ax2); k=np.clip(m*1.5,0,1)*(.75 if (aim is not None and aim[t]>.001) or R is not None else .35); ax=nrm(ax*(1-k)+nrm(ax2+1e-9)*k)
        p.arm(G,P,'r',tg,pole('r'),ax,d); lt=P['hand_l'].copy(); al=G['hand_l']@p.K['l'][:,0]; dl=G['hand_l']@p.K['l'][:,1]
        if two is not None:
            org=P['hand_r']+p.seat('r',ax,d,.013); s=P['upperarm_l']; g=two; reach=sum(p.la['l'])*.985
            if two>.2: g=float(np.clip(two+.0,.14,.6)); cand=[x for x in np.linspace(.14,.50,10)]; g=min(cand,key=lambda x:abs(np.linalg.norm(org+d*x-s)-.42)+.6*abs(x-(last if last is not None else two))); last=g if last is None else last*.8+g*.2; g=last
            pt=org+d*g; fl=nrm(pt-s); al2=fl-d*(fl@d); al2=nrm(al2+1e-9) if np.linalg.norm(al2)>.05 else nrm(al-d*(al@d)); goal=pt-p.seat('l',al2,d,.013); w=1. if np.linalg.norm(goal-s)<reach else 0.; W+=(w-W)*(.30 if w<W else .16) if t else w; e=sm3(np.clip(W,0,1)); lt=lt*(1-e)+goal*e; al=nrm(al*(1-e)+al2*e); dl=nrm(dl*(1-e)+d*e)
        if left is not None: lt,al,dl=left(t,G,P,lt,al,dl)
        p.arm(G,P,'l',lt,pole('l'),al,dl)
        for sd in 'lr':
            for n in('upperarm_','lowerarm_','hand_'): n+=sd; out[n][t]=q_of(G[rig['parent'][n]].T@G[n])
    o={}
    for n,q in out.items():
        q=cont(q)
        if n[:5] in('upper','lower','hand_'):
            for _ in range(2): z=q.copy(); z[1:-1]=nrm(q[:-2]+2*q[1:-1]+q[2:]); q=z
        o[n]=q
    return o
def shield_arm(t,G,P,lt,al,dl):   # 방패는 가슴 앞에 세워 든다(막는 동작에선 원래 팔을 더 따른다)
    C=G['spine_03']; h=P['spine_03']+C@np.array([.17,.02,.36]); k=.62; return lt*(1-k)+h*k,nrm(al*.3+C@np.array([-.95,.1,.25])*.7),nrm(C@np.array([.0,1.,.15]))
def guard(rig,fam):
    """준비 자세: 진짜 칼잡이의 숨 쉬는 자세 + 무기별 손 자리"""
    q,r,t=cut(rig,'Sword_Idle',0,1.66,.82); f=fam; h=Pose(rig).h
    def R(t_,G,P):
        Y=roty(np.arctan2(G['spine_03'][0,2],G['spine_03'][2,2])*.55); pel=P['spine_01']; pos,d={'blade':((-.24,.10,.34),(.22,.62,.76)),'dagger':((-.16,.20,.36),(.25,.45,.86)),'shield':((-.30,.20,.12),(.10,.90,.40)),'katana':((-.06,.02,.34),(.05,.66,.75)),'heavy':((-.14,.10,.28),(.42,.76,.48)),'pole':((-.20,.04,.06),(.10,.20,.97))}[f]; return pel+Y@np.array(pos)*h,nrm(Y@np.array(d,float)),1.
    L=(lambda t_,G,P,lt,al,dl:(P['spine_03']+G['spine_03']@np.array([.17,.10,.30]),nrm(G['spine_03']@np.array([-.45,.55,.7])),nrm(np.array([0,.8,.6])))) if f=='dagger' else shield_arm if f=='shield' else (lambda t_,G,P,lt,al,dl:(P['pelvis']+G['pelvis']@np.array([.27,.10,-.02]),nrm(np.array([-.6,-.6,.4])),nrm(np.array([.1,.3,.9])))) if f=='blade' else None
    r=ground(rig,q,r); q=arms(rig,q,r,None,TWO.get(f),L,R)
    for k in q: q[k][-1]=q[k][0]*(1 if (q[k][0]*q[k][-2]).sum()>=0 else -1)
    r[-1]=r[0]; return q,r,t*0
_g={}
def G0(rig,f):
    if (f,id(rig)) not in _g: _g[(f,id(rig))]=guard(rig,f)
    return _g[(f,id(rig))]
def gpart(rig,f,secs): q,r,t=G0(rig,f); n=max(2,int(secs*FPS)); i=np.arange(n)%(len(r)-1); return {k:cont(v[i]) for k,v in q.items()},r[i],np.zeros((n,3))
def chain(rig,f,names=None,k=1.,rate=None,fwd=.30):
    sq,rt=SEQ[f]; rt=rate or rt; names=names or sq.split(); parts=[gpart(rig,f,.05)]; info=[]; aim=[np.zeros(3)]
    for i,n in enumerate(names):
        nm,a,h,b,am=SEG[n]; big=i==len(names)-1; r_=rt*k*(1.+(.10 if i%2 else 0))
        if big: b=b+.12
        if f=='pole' and n=='K': am=1
        # 예비는 살짝 느리게, 닿기 직전은 더 빠르게(때리는 맛)
        q1,r1,t1=cut(rig,nm,a,h-.05,r_*1.05); q2,r2,t2=cut(rig,nm,h-.05,h+.04,r_*1.18); q3,r3,t3=cut(rig,nm,h+.04,b,r_*(1.05 if not big else .85)); q={x:np.concatenate([q1[x],q2[x][1:],q3[x][1:]]) for x in q1}; r=np.concatenate([r1,r2[1:],r3[1:]]); t=np.concatenate([t1,t1[-1]+t2[1:],t1[-1]+t2[-1]+t3[1:]]); parts.append((q,r,t)); n1=len(r1); info.append((n1,len(r2)+n1-1,len(r)))
        w=np.zeros(len(r)); 
        if am: u=np.arange(len(r)); w=am*np.clip((u-n1*.25)/(n1*.6),0,1); e=len(r); w*=np.clip((e-u)/(e*.22),0,1)
        aim.append(sm3(w))
    parts.append(gpart(rig,f,.62)); aim.append(np.zeros(len(parts[-1][1]))); Q,R,T,st=join(parts,.10)
    # 마지막은 천천히 준비 자세로
    s=st[-1]; m=min(24,len(R)-s); w=sm3(np.linspace(0,1,m))[:,None]
    for x in Q: Q[x][s:s+m]=ts(np.tile(Q[x][s-1],(m,1)),parts[-1][0][x][:m],w)
    R[s:s+m]=R[s-1]*(1-w)+parts[-1][1][:m]*w
    R=ground(rig,Q,R); Q,T=plantf(rig,Q,R,T,fwd); aim=np.concatenate([np.zeros(st[1])]+aim[1:])[:len(R)]
    left=shield_arm if f=='shield' else None; Q=arms(rig,Q,R,aim,TWO.get(f),left); marks=[]
    for i,(a,b,c) in enumerate(info): s=st[i+1]; marks.append((s/FPS,(s+a)/FPS,(s+b)/FPS,(s+c)/FPS))
    # 처음 자세를 준비 자세와 똑같이
    return Q,R,T,[tuple(round(float(x),3) for x in m) for m in marks]
def react(rig,nm,a,b,rate=1.,f='blade',tail=.45,fwd=0.,lay=False,left=None,back=True):
    """맞기·막기: 준비 자세 → 동작 → 준비 자세"""
    P=[gpart(rig,f,.04),cut(rig,nm,a,b,rate)]
    if back: P.append(gpart(rig,f,tail))
    Q,R,T,st=join(P,.06)
    if back:
        s=st[-1]; m=len(R)-s; w=sm3(np.linspace(0,1,m))[:,None]
        for x in Q: Q[x][s:]=ts(np.tile(Q[x][s-1],(m,1)),P[-1][0][x][:m],w)
        R[s:]=R[s-1]*(1-w)+P[-1][1][:m]*w
    if not lay: R=ground(rig,Q,R); Q,T=plantf(rig,Q,R,T,fwd)
    else: T=T*fwd
    return arms(rig,Q,R,None,None,left),R,T
def turned(Q,root,T,yaw):   # 몸 전체를 옆으로 돌려 구르게
    Y=roty(yaw); Q={k:v.copy() for k,v in Q.items()}; Q['pelvis']=cont(q_of(Y@Rq(Q['pelvis']))); return Q,(Y@root.T).T*np.array([1,1,1]),(Y@T.T).T
def all_clips(rig):
    """{이름:(Q,root,T,길이,정보)}"""
    o={}; put=lambda n,Q,R,T,**i:o.__setitem__(n,(Q,R,T,(len(R)-1)/FPS,i))
    for f in SEQ:
        q,r,t=G0(rig,f); put(f+'_guard',q,r,t)
        Q,R,T,mk=chain(rig,f); put(f+'_chain',Q,R,T,beats=[list(m) for m in mk])
        sq=SEQ[f][0].split(); pick=[sq[0],sq[3],sq[-1]] if f!='dagger' else ['P','B','T']
        for i,n in enumerate(pick): Q,R,T,mk=chain(rig,f,[n],.92); put('%s_%d'%(f,i+1),Q,R,T,swing=[mk[0][1],mk[0][2]])
        # 필살기: 웅크려 힘을 모으고 → 돌진 → 회전 연격 → 뛰어 내려찍기
        nm,a,h,b,_=SEG['D']; q0=cut(rig,nm,.0,.20,1.); hold=({k:np.tile(v[-1],(26,1)) for k,v in q0[0].items()},np.tile(q0[1][-1],(26,1)),np.zeros((26,3)))
        seq=['H1','H2','H3'] if f!='dagger' else ['B','A','H2','H3']; parts=[gpart(rig,f,.05),q0,hold]+[cut(rig,SEG[n][0],SEG[n][1] if n!='D' else .20,SEG[n][3],1.22) for n in ['D']+seq]+[cut(rig,HV,2.10,2.50,.95),cut(rig,HV,2.50,3.40,1.05),gpart(rig,f,.6)]
        Q,R,T,st=join(parts,.10); s=st[-1]; m=len(R)-s; w=sm3(np.linspace(0,1,m))[:,None]
        for x in Q: Q[x][s:]=ts(np.tile(Q[x][s-1],(m,1)),parts[-1][0][x][:m],w)
        R[s:]=R[s-1]*(1-w)+parts[-1][1][:m]*w; R=ground(rig,Q,R); Q,T=plantf(rig,Q,R,T,.30)
        a_=st[-3]; b_=st[-2]+7; u=np.clip((np.arange(len(R))-a_)/(b_-a_),0,1); jump=4*u*(1-u)*.62; Q=lift_legs(Q,jump/.62); R=R.copy(); R[:,1]+=jump
        # 모으는 동안 떨림
        t=np.arange(st[2],st[3]); R[t,0]+=.006*np.sin(t*2.6); Q=arms(rig,Q,R,None,TWO.get(f),shield_arm if f=='shield' else None); put('ult_'+f,Q,R,T,swing=[st[3]/FPS-.02,b_/FPS+.05],charge=round(st[3]/FPS,3),slam=round(b_/FPS,3))
    put('hit',*react(rig,'Hit_Chest',0,.33,.95,tail=.34)); put('hit_head',*react(rig,'Hit_Head',0,.43,1.05,tail=.34))
    put('block',*react(rig,'Sword_Block',.0,.62,1.35,tail=.30)); put('block_shield',*react(rig,'Shield_OneShot',.05,.62,1.2,f='shield',tail=.3))
    put('parry',*react(rig,'Sword_Block',.02,.34,2.0,tail=.34),swing=[.03,.18]); put('stagger',*react(rig,'Idle_Shield_Break',.0,.80,1.1,tail=.4)); put('guard_break',*react(rig,'Idle_Shield_Break',.0,1.05,.85,tail=.45))
    Q,R,T,mk=chain(rig,'blade',['K'],1.1,fwd=.45); put('riposte',Q,R,T,swing=[mk[0][1]-.04,mk[0][2]+.06])
    # 넘어짐과 일어남: 누운 자리는 뒤로 1.05m
    q,r,t=cut(rig,'Hit_Knockback',0,.83,1.12); Q,R,T,st=join([gpart(rig,'blade',.03),(q,r,t)],.06); T=T*(1.05/max(.01,abs(T[-1,2]))); R=lie_down(rig,Q,R); n=22; Q={k:np.concatenate([v,np.tile(v[-1],(n,1))]) for k,v in Q.items()}; R=np.concatenate([R,np.tile(R[-1],(n,1))]); T=np.concatenate([T,np.tile(T[-1],(n,1))]); put('knock_down',Q,R+T,T*0)
    put('die_launch',Q,R+T*2.0,T*0)
    q,r,t=cut(rig,'LayToIdle',0,1.5,1.15); g=gpart(rig,'blade',.4); QQ,RR,TT,st=join([(q,r,t),g],.3); RR=lie_down(rig,QQ,RR); u=np.linspace(0,1,len(RR)); back=-1.05*(1-sm3(np.clip((u-.45)/.5,0,1))); RR=RR.copy(); QQ,_=plantf(rig,QQ,RR,np.stack([0*back,0*back,0*back],1),1.) if False else (QQ,0); RR[:,2]+=back; put('get_up',QQ,RR,TT*0)
    for n,mir in(('die_back',False),('die_front',True)):
        q,r,t=cut(rig,'Death01',0,2.35,1.25); Q,R,T,st=join([gpart(rig,'blade',.03),(q,r,t)],.08); R=lie_down(rig,Q,R)+T; put(n,Q,R,T*0) if not mir else None
    q,r,t=cut(rig,'Roll',.10,1.30,1.75); Q,R,T,st=join([gpart(rig,'blade',.03),(q,r,t),gpart(rig,'blade',.22)],.10); R=lie_down(rig,Q,R); z=T*0; put('dg_fwd',Q,R,z); Q2,R2,_=turned(Q,R,T,np.pi/2)
    N=len(R2); w=np.clip(np.minimum(np.arange(N)/8,(N-1-np.arange(N))/12),0,1); w=sm3(w); Q3={k:v.copy() for k,v in Q.items()}
    for i in range(N): Q3['pelvis'][i]=q_of(roty(np.pi/2*w[i])@Rq(Q['pelvis'][i:i+1])[0]); 
    R3=np.stack([R[:,0]*np.cos(np.pi/2*w)+R[:,2]*np.sin(np.pi/2*w),R[:,1],-R[:,0]*np.sin(np.pi/2*w)+R[:,2]*np.cos(np.pi/2*w)],1); Q3['pelvis']=cont(Q3['pelvis']); put('dg_roll',Q3,R3,z)
    q,r,t=cut(rig,'Slide_Start',.0,.45,1.35); q2,r2,t2=cut(rig,'Slide_Loop',0,.2,1.); q3,r3,t3=cut(rig,'Slide_Exit',.0,.48,1.1); Q,R,T,st=join([gpart(rig,'blade',.03),(q,r,t),(q2,r2,t2),(q3,r3,t3),gpart(rig,'blade',.2)],.08); R=lie_down(rig,Q,R); N=len(R); w=sm3(np.clip(np.minimum(np.arange(N)/8,(N-1-np.arange(N))/14),0,1)); Q4={k:v.copy() for k,v in Q.items()}
    for i in range(N): Q4['pelvis'][i]=q_of(roty(np.pi/2*w[i])@Rq(Q['pelvis'][i:i+1])[0])
    Q4['pelvis']=cont(Q4['pelvis']); put('dg_slide',Q4,np.stack([R[:,0]*np.cos(np.pi/2*w)+R[:,2]*np.sin(np.pi/2*w),R[:,1],-R[:,0]*np.sin(np.pi/2*w)+R[:,2]*np.cos(np.pi/2*w)],1),T*0)
    return o
def lift_legs(Q,k):   # 뛰는 동안 무릎을 접는다
    Q={a:b.copy() for a,b in Q.items()}
    for sd,(a,b) in(('l',(.75,1.05)),('r',(.35,1.25))):
        for n,s,v in(('thigh_',-1,a),('calf_',1,b)):
            x=s*v*k*.5; q=np.stack([np.sin(x),0*x,0*x,np.cos(x)],1); p=Q[n+sd]; x1,y1,z1,w1=p.T; x2,y2,z2,w2=q.T; Q[n+sd]=cont(np.stack([w1*x2+x1*w2+y1*z2-z1*y2,w1*y2-x1*z2+y1*w2+z1*x2,w1*z2+x1*y2-y1*x2+z1*w2,w1*w2-x1*x2-y1*y2-z1*z2],1))
    return Q
THICK={'pelvis':.115,'spine_03':.12,'head':.10,'hand_l':.02,'hand_r':.02,'lowerarm_l':.045,'lowerarm_r':.045,'upperarm_l':.06,'upperarm_r':.06,'calf_l':.06,'calf_r':.06,'foot_l':.0,'foot_r':.0,'ball_l':.0,'ball_r':.0}
def lie_down(rig,Q,root):
    """구르기·눕기: 살 두께를 생각해 가장 낮은 곳이 땅에 닿게"""
    H=rig['head']; lo=[]
    for t in range(len(root)):
        P=fk(rig,Q,root,t)[1]; lo.append(min((P[n][1]-(H[n][1] if n[:4] in('foot','ball') else th)) for n,th in THICK.items()))
    k=np.array(lo); k=np.where(k<.12,k,np.maximum(0,.12-(k-.12)*.4)); k=np.convolve(np.pad(k,3,'edge'),np.ones(7)/7,'valid'); r=root.copy(); r[:,1]-=k; return r

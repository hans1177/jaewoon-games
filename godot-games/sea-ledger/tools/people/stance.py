"""서 있는 자세와 무기별 파지. 발은 땅에 고정하고, 손은 무기 방향에 맞춰 두 마디 역운동학으로 놓는다.
손 기준: ax = 손목→가운데손가락, out = 엄지 쪽(자루가 나가는 쪽). scripts/human.gd _pose 와 같은 약속."""
from motion import *
def frame(a,b):   # a 를 첫 축, b 를 둘째 축에 가깝게
    a=nrm(np.array(a,float)); b=np.array(b,float); b=nrm(b-a*(a@b)); return np.stack([a,b,np.cross(a,b)],1)
def ik(p0,l1,l2,tgt,pole):
    d=tgt-p0; L=np.linalg.norm(d); L2=min(L,(l1+l2)*.997); u=d/max(L,1e-6); a=(l1*l1-l2*l2+L2*L2)/(2*L2); h=np.sqrt(max(0,l1*l1-a*a)); q=pole-u*(pole@u); q=nrm(q); return p0+u*a+q*h, p0+u*L2
class Pose:
    def __init__(s,rig):
        s.r=rig; H=rig['head']; s.H=H; s.K={}; s.C={}
        for sd in 'lr':
            hand,mid=H['hand_'+sd],H['middle_01_'+sd]; ow=nrm(H['index_01_'+sd]-H['pinky_01_'+sd]); ax=nrm(mid-hand); ax=nrm(ax-ow*(ax@ow)); s.K[sd]=frame(ax,ow); bk=s.K[sd][:,2]*(1 if sd=='r' else -1); s.C[sd]=((mid-hand)*.82,-bk)   # 자루 = 마디 줄과 나란히, 손바닥 안쪽
        s.la={sd:(np.linalg.norm(H['lowerarm_'+sd]-H['upperarm_'+sd]),np.linalg.norm(H['hand_'+sd]-H['lowerarm_'+sd])) for sd in 'lr'}
        s.ll={sd:(np.linalg.norm(H['calf_'+sd]-H['thigh_'+sd]),np.linalg.norm(H['foot_'+sd]-H['calf_'+sd])) for sd in 'lr'}; s.h=H['head'][1]/1.56
    def seat(s,sd,ax,out,r=.0225):   # 손목에서 자루 자리까지
        out=nrm(np.array(out,float)); ax=np.array(ax,float); ax=ax-out*(ax@out); return frame(ax,out)@s.K[sd].T@(s.C[sd][0]+s.C[sd][1]*(r+.0115))
    def arm(s,G,P,sd,tgt,pole,ax,out):
        """어깨에서 손까지. 팔뚝 비틀림은 손을 절반 따라간다"""
        out=nrm(np.array(out,float)); ax=np.array(ax,float); ax=ax-out*(ax@out)   # 자루 방향이 먼저
        u,l,h=['%s_%s'%(n,sd) for n in ('upperarm','lowerarm','hand')]; H=s.H
        if getattr(s,'girdle',0):
            cl='clavicle_'+sd; v=nrm(tgt-P[u]); rest=nrm(np.array([.55 if sd=='l' else -.55,-.8,.15])); ang=np.arccos(np.clip(v@rest,-1,1)); axx=np.cross(rest,v)
            if np.linalg.norm(axx)>1e-3: a_=min(.42,ang*.20)*s.girdle; axx=nrm(axx); G[cl]=Rq(np.append(axx*np.sin(a_/2),np.cos(a_/2)))@G['spine_03']; P[u]=P[cl]+G[cl]@(H[u]-H[cl])
        
        hr=frame(ax,out)@s.K[sd].T; r_h=nrm(np.cross(H[l]-H[u],H[h]-H[l])); Fu=frame(H[l]-H[u],r_h).T; Fl=frame(H[h]-H[l],r_h).T
        def solve(pl):   # 팔꿈치 자리 하나에 대해 팔뚝이 얼마나 비틀리나
            el,hd=ik(P[u],*s.la[sd],tgt,pl); hinge=nrm(np.cross(el-P[u],hd-el)+1e-9); up=frame(el-P[u],hinge)@Fu; lo=frame(hd-el,hinge)@Fl; d=nrm(hd-el)
            f=np.cross(d,[0,0,1.]); f=nrm(f) if np.linalg.norm(f)>.2 else nrm(np.cross(d,[1.,0,0])); g=hr@lo.T@f; g=nrm(g-d*(g@d)); return el,hd,up,lo,d,np.arctan2(np.cross(f,g)@d,f@g)
        if hasattr(s,'mem'):   # 팔꿈치를 돌려 보며 손목이 가장 편한 자리를 고르고, 앞 프레임과 이어지게 한다
            v=nrm(tgt-P[u]); q0=nrm(pole-v*(pole@v)+1e-9); q1=np.cross(v,q0); pf=s.mem.get('f'+sd); pt=s.mem.get('t'+sd,0.); pq=s.mem.get('q'+sd); best=None
            for a in np.linspace(-1.5,1.5,25):
                q=q0*np.cos(a)+q1*np.sin(a); r=solve(q); tw=r[5]+2*np.pi*np.round((pt-r[5])/(2*np.pi)); jump=0 if pq is None else np.arccos(np.clip(q@nrm(pq-v*(pq@v)+1e-9),-1,1))
                c=(tw/1.5)**4*.5+(tw/1.5)**2+(a/1.1)**2*.8+(jump/.35)**2*(pf is not None)+max(0,abs(tw)-1.9)**2*30
                if best is None or c<best[0]: best=(c,a,tw,r,q)
            _,a,tw,(el,hd,up,lo,d,_),q=best; s.mem['f'+sd]=a; s.mem['t'+sd]=tw; s.mem['q'+sd]=q; k=.70
        else: el,hd,up,lo,d,tw=solve(pole); k=.55
        G[u]=up; tk=tw*k; K=np.array([[0,-d[2],d[1]],[d[2],0,-d[0]],[-d[1],d[0],0]]); G[l]=(np.eye(3)+np.sin(tk)*K+(1-np.cos(tk))*K@K)@lo; G[h]=hr; P[l]=el; P[h]=hd
    def leg(s,G,P,sd,foot,yaw):
        t,c,f=['%s_%s'%(n,sd) for n in ('thigh','calf','foot')]; H=s.H; kn,ft=ik(P[t],*s.ll[sd],foot,np.array([np.sin(yaw)*.7,0,1.])); x=np.array([np.cos(yaw),0,-np.sin(yaw)])
        G[t]=frame(kn-P[t],x)@frame(H[c]-H[t],[1,0,0]).T; G[c]=frame(ft-kn,x)@frame(H[f]-H[c],[1,0,0]).T; G[f]=roty(yaw); G['ball_'+sd]=roty(yaw)
    def step(s,G,P,sd,foot,yaw,lift=0.,knee=0.):
        """foot = 발목 목표(땅에 디딘 높이 기준). 닿지 않으면 뒤꿈치를 들어 닿게 한다. lift = 발을 든 높이"""
        H=s.H; Y=roty(yaw); bl=Y@(H['ball_'+sd]-H['foot_'+sd]); L=sum(s.ll[sd])*.992; hip=P['thigh_'+sd]; foot=foot+np.array([0,lift,0]); p=min(.75,lift*2.2)
        while p<1.05:
            c,q=np.cos(p),np.sin(p); X=Y@np.array([[1,0,0],[0,c,-q],[0,q,c]]); an=foot+bl-X@Y.T@bl
            if np.linalg.norm(an-hip)<=L: break
            p+=.04
        t,ca,f=['%s_%s'%(n,sd) for n in ('thigh','calf','foot')]; sx=1 if sd=='l' else -1; kn,ft=ik(hip,*s.ll[sd],an,Y@np.array([sx*(.12+knee),.1,1.])); x=nrm(np.cross(nrm(ft-hip),Y@np.array([0,0,-1.]))); x=x*np.sign(x@(Y@np.array([1.,0,0])))
        G[t]=frame(kn-hip,x)@frame(H[ca]-H[t],[1,0,0]).T; G[ca]=frame(ft-kn,x)@frame(H[f]-H[ca],[1,0,0]).T; G[f]=X; G['ball_'+sd]=Y if lift<.03 else X
    def local(s,G):
        Q={}
        for n in s.r['names']:
            if n in G and n in MAP: p=s.r['parent'][n]; Q[n]=q_of(G[n] if p not in G or p=='Root' else G[p].T@G[n])
        return Q
def hold(k,p,G,P,t,L):
    """무기별 손 자리. 몸 앞 +Z, 왼쪽 +X. 숨쉬기로 아주 조금 움직인다"""
    h=p.h; br=.004*np.sin(2*np.pi*t/L*2); C=G['spine_03']; fw=C@np.array([0,0,1.]); fw[1]=0; Y=frame([fw[2],0,-fw[0]],[0,1,0]); pel=P['pelvis']; at=lambda x,y,z: np.array([pel[0],0,pel[2]])+Y@np.array([x,0,z])*h+np.array([0,y*h+br,0]); D=lambda *v:Y@nrm(np.array(v,float)); o={}
    def relax(sd,sw=1):
        g=1 if sd=='l' else -1; S=P['upperarm_'+sd]; a=sum(p.la[sd]); o[sd]=(S+Y@np.array([g*.035,-.945,.085])*a,D(g*.55,0,-1),D(-g*.16,-1,.20),D(-g*.62,.1,.78))
    if k=='': relax('r'); o['l']=(at(.205,.985,.105),D(1,.05,-.8),D(-.70,-.62,.36),D(.25,.15,.95))
    elif k=='blade':   # 칼끝을 앞쪽 아래로 늘어뜨리고, 왼손은 허리띠에
        o['r']=(at(-.27,.885,.13),D(-.7,0,-1),D(.05,-.80,-.42),D(.10,-.45,.88)); o['l']=(at(.20,1.005,.10),D(1,.05,-.55),D(-.72,-.45,.42),D(.1,.45,.9))
    elif k=='pole':    # 자루를 세워 짚는다
        o['r']=(at(-.32,1.13,.27),D(-.6,-1,-.3),D(.40,-.10,.92),D(-.05,1,.04)); relax('l')
    elif k=='bow':     # 쇠뇌를 가슴 아래에 비스듬히, 두 손으로
        d=D(.70,.16,.70); r=at(-.15,1.00,.20); ax=D(.35,-.62,.25); al=D(-.9,.10,.15); o['r']=(r,D(-1,-.5,-.35),ax,d); o['l']=(r+p.seat('r',ax,d)+d*.30*h-p.seat('l',al,d),D(.8,-1,-.1),al,d)
    elif k=='shield':  # 방패는 앞팔에, 도끼는 옆으로 내려 든다
        o['l']=(at(.06,1.10,.30),D(1,-.75,-.1),D(-.95,.12,.25),D(0,1,.1)); o['r']=(at(-.29,.88,.12),D(-.7,0,-1),D(.05,-.85,-.35),D(.06,-.38,.90))
    elif k=='sight':   # 아스트롤라베를 눈높이에 매달아 본다
        o['r']=(at(-.20,1.47,.42),D(-.8,-1,-.1),D(.15,-.93,.30),D(.35,.05,.93)); relax('l')
    elif k=='arch':   # 활을 왼손에 느슨히 세워 든다
        o['l']=(at(.27,.93,.20),D(.8,-.3,-1),D(-.12,-.55,.80),D(.05,.86,.50)); relax('r')
    elif k in ('fire','pfire'):   # 들어 올려 겨누고 쏘면 튕긴다
        q=t/L; up=np.clip(q/.26,0,1); up=up*up*(3-2*up); dn=np.clip((q-.80)/.20,0,1); dn=dn*dn*(3-2*dn); e=up*(1-dn); kick=np.exp(-max(0,q-.52)*22)*(q>=.52)
        if k=='fire':
            o=hold('bow',p,G,P,t,L); d=D(.06,.02+.20*kick,1); r=at(-.13,1.415,.15-.07*kick); ax=D(.45,-.75,.35); al=D(-.9,.18,.1); f={'r':(r,D(-1,-.35,-.2),ax,d),'l':(r+p.seat('r',ax,d)+d*.33*h-p.seat('l',al,d),D(.45,-1,.1),al,d)}
        else:
            o=hold('blade',p,G,P,t,L); d=D(.10,.03+.55*kick,1); f={'r':(at(-.10,1.42,.62-.10*kick),D(-.8,-1,0),D(.05,-.75,.55),d)}
        for sd in f:
            a,b=o[sd],f[sd]; mix=lambda u,v:nrm(u*(1-e)+v*e); o[sd]=(a[0]*(1-e)+b[0]*e+np.array([0,0,.10*h*np.sin(np.pi*e)*(k=='fire')]),mix(a[1],b[1]),mix(a[2],b[2]),mix(a[3],b[3]))
    return o
def stand(rig,Q0,root0,k):
    """모션캡처의 숨쉬기·무게 옮김은 남기고 다리·팔을 다시 놓는다"""
    p=Pose(rig); N=len(root0); H=rig['head']; out={}; m=root0.mean(0); h=p.h; R=np.zeros_like(root0); fy=H['foot_l'][1]
    for t in range(N):
        G,P=fk(rig,Q0,root0,t); sway=(root0[t]-m)*.8; ph_=2*np.pi*t/N; root=np.array([.030*h+.006*h*np.sin(ph_)+sway[0]*.4,H['pelvis'][1]-.018*h+sway[1]*.4,.004*h*np.sin(ph_+1)+sway[2]*.4]); R[t]=root
        for n in ('pelvis','spine_01','spine_02','spine_03'):   # 허리는 곧게, 흔들림만
            q=q_of(G[n]); q=q*np.sign(q[3]); G[n]=Rq(slerp(np.array([0,0,0,1.]),q,np.array([.45])))
        roll=lambda a:Rq(np.array([0,0,np.sin(a/2),np.cos(a/2)])); tilt=lambda a:Rq(np.array([np.sin(a/2),0,0,np.cos(a/2)]))
        bz=np.sin(2*ph_); G['pelvis']=roll(.075)@roty(-.10)@tilt(.03)@G['pelvis']; G['spine_01']=roll(.02)@roty(-.05)@tilt(-.03)@G['spine_01']; G['spine_02']=roll(-.035)@tilt(-.045-.010*bz)@G['spine_02']; G['spine_03']=roll(-.055)@roty(.04)@tilt(-.02-.018*bz)@G['spine_03']; hq=lambda n,a_:Rq(slerp(np.array([0,0,0,1.]),q_of(G[n])*np.sign(q_of(G[n])[3]),np.array([a_]))); G['neck_01']=tilt(.02)@roll(-.02)@hq('neck_01',.5); G['head']=tilt(-.02)@roll(.03)@hq('head',.7)
        P={'Root':np.zeros(3)}
        for n in rig['names']:
            q=rig['parent'][n]
            if not q: continue
            if n not in G or n not in MAP: G[n]=G.get(q,np.eye(3))
            if n.startswith('clavicle'): G[n]=G['spine_03']@Rq(np.array([0,0,(-1 if n[-1]=='l' else 1)*np.sin(.045-.012*np.sin(2*ph_)),np.cos(.045)]))
            P[n]=root if n=='pelvis' else P[q]+G.get(q,np.eye(3))@(H[n]-H[q])
        p.leg(G,P,'l',np.array([.068*h,fy,-.035*h]),.18); p.leg(G,P,'r',np.array([-.105*h,fy,.070*h]),-.50)
        for sd,a in hold(k,p,G,P,t,N).items(): p.arm(G,P,sd,*a)
        for n,q in p.local(G).items(): out.setdefault(n,[]).append(q)
    return {n:cont(np.array(q)) for n,q in out.items()},R
ARMN=lambda sd:['clavicle_'+sd,'upperarm_'+sd,'lowerarm_'+sd,'hand_'+sd]
def carry(rig,Q0,root0,k):
    """걷고 뛸 때: 다리·몸통은 모션캡처 그대로, 든 팔만 자세 쪽으로 당긴다"""
    p=Pose(rig); w={'blade':{'r':.72},'pole':{'r':.96},'bow':{'r':1.,'l':1.},'shield':{'l':1.,'r':.65},'sight':{'r':.0},'arch':{'l':.75}}[k]; out={n:q.copy() for n,q in Q0.items()}; N=len(root0)
    for t in range(N):
        G,P=fk(rig,Q0,root0,t); kk='blade' if k=='sight' else k
        for sd,a in hold(kk,p,G,P,t,N).items():
            if w.get(sd,0)<=0: continue
            a=list(a); a[0]=a[0]+np.array([0,(P['pelvis'][1]-rig['head']['pelvis'][1])*.8,0]); p.arm(G,P,sd,*a)
            for n in ARMN(sd)[1:]:
                l=q_of(G[rig['parent'][n]].T@G[n]); out[n][t]=slerp(Q0[n][t],l,np.array([w[sd]]))
    return {n:cont(q) for n,q in out.items()},root0
HOLDS=['blade','pole','bow','shield','sight','arch']
def plant(rig,Q,root,speed,L):
    """걷기·달리기: 디딘 발이 미끄러지지 않게 땅에 붙이고, 뒤꿈치가 들릴 때 발가락을 꺾는다"""
    p=Pose(rig); N=len(root)-1; H=rig['head']; F=[fk(rig,Q,root,t) for t in range(N)]; dt=L/N; out={n:q.copy() for n,q in Q.items()}; D_={}
    for sd in 'lr':
        b=np.array([f[1]['ball_'+sd] for f in F]); lo=b[:,1].min(); v=(np.roll(b[:,2],-1)-np.roll(b[:,2],1))/(2*dt); v[[0,-1]]=v[[1,-2]]; c=(b[:,1]<lo+.035)&(v<-.35*speed)
        k=int(np.argmin(c)); idx=[(k+i)%N for i in range(N)]; runs=[];cur=[]
        for i in idx+[idx[0]]:
            if c[i] and len(cur)<N: cur.append(i)
            elif cur: runs.append(cur); cur=[]
        w=np.zeros(N); tg=b.copy()
        if runs:
            r=max(runs,key=len); m=len(r); mid=(m-1)/2; z0=np.mean([b[i,2]+speed*dt*(j-mid) for j,i in enumerate(r)]); x0=np.mean(b[r,0])
            for j in range(-4,m+4):
                i=r[0]+j; i%=N; tg[i]=[x0,lo,z0-speed*dt*(j-mid)]; e=1. if 0<=j<m else (.5+.5*np.cos(np.pi*((-j) if j<0 else j-m+1)/5)); w[i]=max(w[i],e)
        D_[sd]=(tg-b)*w[:,None]; D_['w'+sd]=w
    for t in range(N):
        G,P=F[t]
        for sd in 'lr':
            t_,ca,f=['%s_%s'%(n,sd) for n in ('thigh','calf','foot')]; an=P[f]+D_[sd][t]; hip=P[t_]; pole=nrm(P[ca]-hip-(P[f]-hip)*((P[ca]-hip)@(P[f]-hip))/((P[f]-hip)@(P[f]-hip))+np.array([0,0,.02])); kn,ft=ik(hip,*s_ll(p,sd),an,pole); x=nrm(np.cross(nrm(ft-hip),-pole)); x=x*np.sign(x@G[t_][:,0])
            G[t_]=frame(kn-hip,x)@frame(H[ca]-H[t_],[1,0,0]).T; G[ca]=frame(ft-kn,x)@frame(H[f]-H[ca],[1,0,0]).T
            fw=G[f]@np.array([0,0,1.]); flat=roty(np.arctan2(fw[0],fw[2])); a,b_=q_of(G['ball_'+sd]),q_of(flat); G['ball_'+sd]=Rq(slerp(a,b_,np.array([D_['w'+sd][t]*.9])))
            for n in (t_,ca,f,'ball_'+sd): out[n][t]=q_of(G[rig['parent'][n]].T@G[n])
    for n in out: out[n][-1]=out[n][0]; out[n]=cont(out[n])
    return out
def s_ll(p,sd): return p.ll[sd]
def soften(Q,k=2):   # 잔떨림 지우기(고리 모양이라 끝과 처음도 이어서)
    o={}
    for n,q in Q.items():
        q=cont(q); b=q[:-1].copy()
        for _ in range(k):
            a=np.roll(b,1,0); c=np.roll(b,-1,0); a*=np.sign((a*b).sum(-1,keepdims=True)); c*=np.sign((c*b).sum(-1,keepdims=True)); b=nrm(a+2*b+c)
        o[n]=cont(np.concatenate([b,b[:1]*np.sign((b[:1]*b[-1:]).sum())]))
    return o
def even(Q,root):
    """좌우를 반 박자 어긋난 거울로 평균 내어 절뚝임·치우침을 없앤다"""
    N=len(root)-1; sh=N/2; o={}
    def at(q,t): i=int(np.floor(t))%N; k=t-np.floor(t); return slerp(q[i:i+1],q[(i+1)%N:(i+1)%N+1],np.array([[k]]))[0]
    sw=lambda n: n[:-1]+('r' if n[-1]=='l' else 'l') if n[-2:] in('_l','_r') else n
    for n,q in Q.items():
        m=Q[sw(n)]; r=np.array([at(m,t+sh) for t in range(N)])*np.array([1,-1,-1,1.]); o[n]=cont(slerp(q[:-1],r,np.full((N,1),.5))); o[n]=np.concatenate([o[n],o[n][:1]])
    rr=root[:-1]; i=(np.arange(N)+int(round(sh)))%N; ro=(rr+rr[i]*np.array([-1,1,1]))/2; return o,np.concatenate([ro,ro[:1]])
def gait(rig,Q,root,run):
    """걷기·달리기의 팔: 반대쪽 다리에 맞춰 시원하게 흔들고, 손바닥은 몸 안쪽, 손목은 힘을 뺀다"""
    p=Pose(rig); N=len(root)-1; o={n:q.copy() for n,q in Q.items()}; ph={}
    F=[fk(rig,Q,root,t) for t in range(N)]
    for sd in 'lr': a=np.array([np.arctan2(-(f[1]['calf_'+sd]-f[1]['thigh_'+sd])[2],-(f[1]['calf_'+sd]-f[1]['thigh_'+sd])[1]) for f in F]); ph[sd]=a-a.mean()   # 허벅지가 앞이면 -
    for t in range(N):
        G,P=F[t]
        for sd,op in (('l','r'),('r','l')):
            g=1 if sd=='l' else -1; S=P['upperarm_'+sd]; la,lb=p.la[sd]; sw=-ph[op][t]; back=max(0,-sw); front=max(0,sw)
            if run: up=-.34+sw*1.02; el=1.72-back*.10+front*.12; ab=.17
            else: up=-.03+sw*.78; el=.20+front*.62; ab=.115
            u=np.array([g*np.sin(ab),-np.cos(ab)*np.cos(up),np.cos(ab)*np.sin(up)]); a2=up+el; inn=(.30 if run else .10)+front*.25; w=np.array([-g*np.sin(inn)*(.75 if run else .5)+g*np.sin(ab)*.5,-np.cos(a2)*np.cos(inn),np.sin(a2)*np.cos(inn)]); C=G['spine_03']; Y=roty(np.arctan2(C[0,2],C[2,2])*.6)
            hd=S+Y@(u*la+nrm(w)*lb); fa=nrm(Y@w); e=S+Y@u*la; k=np.clip(fa[2],0,1); out=Y@(np.array([-g*.30,.1,1.])*(1-k)+np.array([-g*.35,1.,.15])*k); ax=nrm(fa+Y@np.array([-g*.12,-.10,0])); p.arm(G,P,sd,hd,nrm(e-(S+hd)/2),ax,out)
            for n in ARMN(sd)[1:]: o[n][t]=q_of(G[rig['parent'][n]].T@G[n])
    for n in o: o[n][-1]=o[n][0]
    return soften(o,1),root

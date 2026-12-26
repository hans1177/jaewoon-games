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
            hand,mid,th=H['hand_'+sd],H['middle_01_'+sd],H['thumb_02_'+sd]; ax=nrm(mid-hand); s.K[sd]=frame(ax,th-hand); bk=s.K[sd][:,2]*(1 if sd=='r' else -1); s.C[sd]=(mid-hand)*.80-bk*.026   # 자루가 지나는 자리(손바닥 안)
        s.la={sd:(np.linalg.norm(H['lowerarm_'+sd]-H['upperarm_'+sd]),np.linalg.norm(H['hand_'+sd]-H['lowerarm_'+sd])) for sd in 'lr'}
        s.ll={sd:(np.linalg.norm(H['calf_'+sd]-H['thigh_'+sd]),np.linalg.norm(H['foot_'+sd]-H['calf_'+sd])) for sd in 'lr'}; s.h=H['head'][1]/1.56
    def seat(s,sd,ax,out):   # 손목에서 자루 자리까지
        out=nrm(np.array(out,float)); ax=np.array(ax,float); ax=ax-out*(ax@out); return frame(ax,out)@s.K[sd].T@s.C[sd]
    def arm(s,G,P,sd,tgt,pole,ax,out):
        """어깨에서 손까지. 팔뚝 비틀림은 손을 절반 따라간다"""
        out=nrm(np.array(out,float)); ax=np.array(ax,float); ax=ax-out*(ax@out)   # 자루 방향이 먼저
        u,l,h=['%s_%s'%(n,sd) for n in ('upperarm','lowerarm','hand')]; H=s.H; el,hd=ik(P[u],*s.la[sd],tgt,pole)
        hr=frame(ax,out)@s.K[sd].T; hinge=nrm(np.cross(el-P[u],hd-el)+1e-9)
        r_h=nrm(np.cross(H[l]-H[u],H[h]-H[l])); G[u]=frame(el-P[u],hinge)@frame(H[l]-H[u],r_h).T; lo=frame(hd-el,hinge)@frame(H[h]-H[l],r_h).T
        d=nrm(hd-el); rel=hr@lo.T; f=np.cross(d,[0,0,1.]); f=nrm(f) if np.linalg.norm(f)>.2 else nrm(np.cross(d,[1.,0,0])); g=rel@f; g=nrm(g-d*(g@d)); tw=np.arctan2(np.cross(f,g)@d,f@g)
        tw*=.55; K=np.array([[0,-d[2],d[1]],[d[2],0,-d[0]],[-d[1],d[0],0]]); G[l]=(np.eye(3)+np.sin(tw)*K+(1-np.cos(tw))*K@K)@lo; G[h]=hr; P[l]=el; P[h]=hd
    def leg(s,G,P,sd,foot,yaw):
        t,c,f=['%s_%s'%(n,sd) for n in ('thigh','calf','foot')]; H=s.H; kn,ft=ik(P[t],*s.ll[sd],foot,np.array([np.sin(yaw)*.7,0,1.])); x=np.array([np.cos(yaw),0,-np.sin(yaw)])
        G[t]=frame(kn-P[t],x)@frame(H[c]-H[t],[1,0,0]).T; G[c]=frame(ft-kn,x)@frame(H[f]-H[c],[1,0,0]).T; G[f]=roty(yaw); G['ball_'+sd]=roty(yaw)
    def local(s,G):
        Q={}
        for n in s.r['names']:
            if n in G and n in MAP: p=s.r['parent'][n]; Q[n]=q_of(G[n] if p not in G or p=='Root' else G[p].T@G[n])
        return Q
def hold(k,p,G,P,t,L):
    """무기별 손 자리. 몸 앞 +Z, 왼쪽 +X. 숨쉬기로 아주 조금 움직인다"""
    h=p.h; br=.004*np.sin(2*np.pi*t/L*2); C=G['spine_03']; fw=C@np.array([0,0,1.]); fw[1]=0; Y=frame([fw[2],0,-fw[0]],[0,1,0]); pel=P['pelvis']; at=lambda x,y,z: np.array([pel[0],0,pel[2]])+Y@np.array([x,0,z])*h+np.array([0,y*h+br,0]); D=lambda *v:Y@nrm(np.array(v,float)); o={}
    def relax(sd,sw=1):
        g=1 if sd=='l' else -1; S=P['upperarm_'+sd]; a=sum(p.la[sd]); o[sd]=(S+Y@np.array([g*.055,-.955,.10])*a,D(g*.55,0,-1),D(-g*.10,-1,.16),D(-g*.42,.1,.9))
    if k=='': relax('l'); relax('r')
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
        G,P=fk(rig,Q0,root0,t); sway=(root0[t]-m)*.8; root=np.array([.018*h+sway[0],H['pelvis'][1]-.022*h+sway[1]*.5,sway[2]]); R[t]=root
        for n in ('pelvis','spine_01','spine_02','spine_03'):   # 허리는 곧게, 흔들림만
            q=q_of(G[n]); q=q*np.sign(q[3]); G[n]=Rq(slerp(np.array([0,0,0,1.]),q,np.array([.45])))
        roll=lambda a:Rq(np.array([0,0,np.sin(a/2),np.cos(a/2)])); tilt=lambda a:Rq(np.array([np.sin(a/2),0,0,np.cos(a/2)]))
        G['pelvis']=roll(.045)@roty(.05)@G['pelvis']; G['spine_01']=roll(.01)@tilt(-.02)@G['spine_01']; G['spine_02']=roll(-.02)@tilt(.0)@G['spine_02']; G['spine_03']=roll(-.03)@tilt(.045)@G['spine_03']; G['neck_01']=tilt(.10)@roty(.0)@Rq(slerp(np.array([0,0,0,1.]),q_of(G['neck_01']),np.array([.7]))) 
        P={'Root':np.zeros(3)}
        for n in rig['names']:
            q=rig['parent'][n]
            if not q: continue
            if n not in G or n not in MAP: G[n]=G.get(q,np.eye(3))
            if n.startswith('clavicle'): G[n]=G['spine_03']@Rq(np.array([0,0,(-1 if n[-1]=='l' else 1)*np.sin(.035),np.cos(.035)]))
            P[n]=root if n=='pelvis' else P[q]+G.get(q,np.eye(3))@(H[n]-H[q])
        p.leg(G,P,'l',np.array([.085*h,fy,-.02*h]),.16); p.leg(G,P,'r',np.array([-.125*h,fy,.075*h]),-.42)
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

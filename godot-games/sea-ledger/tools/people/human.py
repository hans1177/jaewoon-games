from wear import *
from stance import frame
sex=sys.argv[1]; m=Maker(sex); C='a/clothes/'; F_=sex=='f'
c0=Clo(C+'toigo_fisherman_sweater'); PP0=c0.fit(m.V); hem=PP0[:,1].min()
top,TP=m.clo('doublet',C+'toigo_fisherman_sweater',0.02)
pants,PP=m.clo('hose',C+'toigo_wool_pants',0.0,keep=lambda p,w:p[1]<hem+.55)
wide,WP=m.clo('wide',C+'toigo_harem_pants',0.0,keep=lambda p,w:p[1]<hem+.55)
m.clo('boots_tall',C+'rehmanpolanski_viking_boots'); m.clo('shoes_low',C+'toigo_ankle_boots_'+('female' if F_ else 'male'))
def covered(P,mg,cond):
    k=cKDTree(P); d,_=k.query(m.V); return {int(i) for i in BVI if d[i]<mg and cond(m.V[i],W[i])}
arm=[JI['lowerarm_l'],JI['lowerarm_r']]; hnd=[i for n,i in JI.items() if any(x in n for x in ('hand','index','middle','ring','pinky','thumb'))]
ny=TP[:,1].max(); sl=np.abs(TP[:,0]).max(); pt=PP[:,1].max()
hide=covered(TP,0.9,lambda v,w: v[1]<ny-0.55 and v[1]>pt-1.2 and w[hnd].sum()<0.02 and abs(v[0])<sl-0.45)|{int(i) for i in BVI if m.V[i][1]<pt-.2 and W[i][hnd].sum()<.02 and W[i][arm].sum()<.02}
json.dump(sorted(hide),open(f'hide_{sex}.json','w')); m.body(hide)
m.clo('eyes','a/eyes/low-poly'); m.clo('lashes','a/eyelashes/eyelashes0'+('2' if F_ else '1')); m.clo('brow','a/eyebrows/eyebrow0'+('05' if F_ else '01')); [m.clo('brow%d'%(i+2),'a/eyebrows/eyebrow0'+n) for i,n in enumerate(('02','08','11') if F_ else ('04','07','10'))]
for h in ['short02','short04','short01','ponytail01']+(['braid01','long01','bob01'] if F_ else ['long01']): m.clo('hair_'+h,'a/hair/'+h)
if not F_: m.clo('beard_full',C+'grinsegold_beard_sigmund_wip'); None
w=Wear(m,TP,PP,hem); BP=[p for p in m.parts if p['name']=='boots_tall'][0]; BV_=BP['p']/S+np.array([0,m.gy,0]); LP=[p for p in m.parts if p['name']=='shoes_low'][0]; LV=LP['p']/S+np.array([0,m.gy,0])
def around(V,sg,y,mg,n=28,h=.28,tilt=0.,k=2):
    q=V[(np.sign(V[:,0])==sg)]; zc=0; yy=q[:,1]-(q[:,2]-np.median(q[:,2]))*tilt; q=q[np.abs(yy-y)<h]; H=Hull(np.stack([q[:,0],np.zeros(len(q)),q[:,2]],1),n); r_,c_=H.ring(0,mg,h=9,k=k); return H.th,r_,c_
def loop(V,sg,y,mg,tilt=0.,**k):
    t_,r_,c_=around(V,sg,y,mg,tilt=tilt,**k); z=c_[1]+np.cos(t_)*r_; q=V[np.sign(V[:,0])==sg]; return np.stack([c_[0]+np.sin(t_)*r_,y+(z-np.median(q[:,2]))*tilt,z],1)
bt=BV_[:,1].max(); bb_=BV_[:,1].min(); g=[];g2=[];g3=[];g4=[]
for sg in(-1,1):
    rw=[loop(BV_,sg,min(bt-.30,bt+y),a)+np.array([0,max(0,y+.30),0]) for y,a in ((-.25,.03),(.10,.07),(.17,.15),(.08,.24),(-.35,.30),(-.80,.34),(-.86,.30),(-.80,.26))]; g.append(tube(rw))
    ak=bb_+1.05; L1=loop(BV_,sg,ak,.05,.55); g2.append(sweep(L1,.03,.085,7,True)); L2=loop(BV_,sg,bt-1.25,.04); g2.append(sweep(L2,.028,.075,7,True))
    f=L1[int(np.argmax(L1[:,0]*sg+L1[:,2]*.8))]+np.array([sg*.05,0,.03]); g3.append(sweep([f+np.array([-.02*x*sg,y*.12,x*.10]) for x,y in((-1,-1),(1,-1),(1,1),(-1,1))],.022,n=6,closed=True))
    lb=LV[:,1].min(); L3=loop(LV,sg,lb+.95,.05,.45); g4.append(sweep(L3,.026,.075,7,True)); f=L3[int(np.argmax(L3[:,0]*sg+L3[:,2]*.8))]+np.array([sg*.05,0,.03]); g3.append(sweep([f+np.array([-.02*x*sg,y*.11,x*.10]) for x,y in((-1,-1),(1,-1),(1,1),(-1,1))],.020,n=6,closed=True))
w.piece('boot_cuff',join(*g)); w.piece('boot_strap',join(*g2)); w.piece('boot_buckle',join(g3[0],g3[2])); w.piece('shoe_strap',join(*g4)); w.piece('shoe_buckle',join(g3[1],g3[3]))
yb=hem+1.15   # 허리띠 높이
knee=m.V[list(JV['joint-l-knee'])].mean(0)[1]; yt=hem-(hem-knee)*.52
# --- 조끼(저킨): 몸통 + 주름 자락 + 가두리 + 단추
P,u,F=w.vest(.09,yb-.45,neck=.35); w.piece('jerkin',(P,u,F)); w.piece('jerkin_trim',w.rim(P)); 
w.skirt('jerkin_skirt',yb+.12,yt,.14,.55,.10,18,.10)
w.piece('buttons',w.disc_line(yb+.45,ny-.75,8 if not F_ else 7,.075,.12,TP))
# --- 상인 긴 코트: 앞이 트인 긴 옷, 모피 깃
P,u,F=w.vest(.15,yb-.45,sleeve=.62,neck=.2,vneck=4.2); w.piece('coat',(P,u,F)); w.piece('coat_trim',w.rim(P,.17)); w.skirt('coat_skirt',yb+.12,knee-.25,.22,1.0,.34,14,.16,rows=16)
# --- 카프탄: 무릎 아래, 넓은 띠
P,u,F=w.vest(.13,yb-.45,sleeve=.75,neck=.3,vneck=2.2); w.piece('caftan',(P,u,F)); w.piece('caftan_trim',w.rim(P,.08)); w.skirt('caftan_skirt',yb+.12,knee-1.2,.20,1.15,.16,10,.10,rows=18)
# --- 저고리: 엇갈린 깃과 고름
def strip(pts,wd,mg,surf,N):
    """몸 위에 붙는 띠: 점마다 가장 가까운 옷 표면으로 붙인다"""
    k=cKDTree(surf); rows=[]; pts=np.array(pts); t=nrm(np.gradient(pts,axis=0))
    for i,p in enumerate(pts):
        d,ix=k.query(p,k=4); q=surf[ix].mean(0); n=nrm(N[ix].mean(0)); s=nrm(np.cross(n,t[i])); rows.append([p*0+q+(p-q)-n*((p-q)@n)+n*(mg if j in(1,2) else 0)+s*wd*e for j,e in enumerate((-1.04,-1,1,1.04))])
    return tube(np.array(rows),close=False)
TN=vnormals(TP,tris([[a for a,_ in q] for q in top.f])); nk=TP[TP[:,1]>ny-.5]; nz=nk[:,2].max(); nx=np.abs(nk[:,0]).max()*.62
def front(x,y): q=TP[(np.abs(TP[:,0]-x)<.45)&(np.abs(TP[:,1]-y)<.45)&(TP[:,2]>0)]; return np.array([x,y,q[:,2].max() if len(q) else nz])
g=[strip([front(x,y) for x,y in zip(np.linspace(-sg*nx,sg*nx*(1.35 if sg>0 else -.15),16),np.linspace(ny-.30,ny-(3.2 if sg>0 else 1.75),16))],.26,.05+.05*(sg>0),TP,TN) for sg in (-1,1)]
w.piece('git',join(*g)); kx=nx*1.35; ky=ny-3.3; kp=front(kx,ky)+np.array([0,0,.16])
w.piece('goreum',join(ell(kp,np.array([.2,.14,.12])),*[tube(np.array([[kp+np.array([dx*t+sx*.13*(1+.3*t),-ln*t,.05+.06*np.sin(t*5+dx)]) for sx in(-1,1)] for t in np.linspace(0,1,12)]),close=False) for dx,ln in ((.25,3.0),(-.2,2.5))]))
# --- 허리띠·버클·주머니 / 넓은 띠
w.piece('belt',w.belt(yb,.2,.30)); f,a=w.at(0,.07); f[1]=yb; h=.27
buck=[sweep([f+np.array([x*h*1.15,y*h,.02]) for x,y in ((-1,-1),(0,-1),(1,-1),(1,0),(1,1),(0,1),(-1,1),(-1,0))],.055,n=6,closed=True),sweep([f+np.array([-h*.9,0,.05]),f+np.array([h*.9,0,.05])],.04,n=6)]; w.piece('buckle',join(*buck))
p,a=w.at(62,.26); p[1]=yb-.55; R=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]); q=rbox(np.zeros(3),np.array([.42,.46,.22])); fl=rbox(np.array([0,.20,.05]),np.array([.45,.28,.22])); st=ell(np.array([0,-.02,.28]),np.array([.06,.06,.05])); Q=join(q,fl,st); w.piece('pouch',(Q[0]@R.T+p,Q[1],Q[2]),w.skw(np.tile(p,(len(Q[0]),1)),yb+.3,yt))
b=w.belt(yb+.05,.52,.30); P=b[0].copy(); P[:,1]+=.05*np.sin(np.arctan2(P[:,0],P[:,2])*3); g=[(P,b[1],b[2])]
for k_ in range(3):
    r0,c_=w.trunk.ring(yb,.36,h=.4); th=w.trunk.th; g.append(sweep(np.stack([c_[0]+np.sin(th)*r0,yb-.32+k_*.36+.10*np.sin(th*2+k_*2),c_[1]+np.cos(th)*r0],1),.10,.17,8,True))
p,a=w.at(28,.34); p[1]=yb; g+= [tube(np.array([[p+np.array([sx*.24*(1+.25*t)+dx*t,-ln*t,.06*np.sin(t*6)+.1*t]) for sx in(-1,-.3,.3,1)] for t in np.linspace(0,1,14)]),close=False) for dx,ln in ((.1,3.2),(.45,2.6))]
w.piece('sash',join(*g))
# --- 모자. 머리 둘레를 재서 씌운다
hd=w.head; eye=m.V[list(JV['joint-l-eye'])].mean(0); by=eye[1]+.40; tl=.03; SY=.62; hy=hd[:,1].max(); th,r,c=headring(m,w,by,tl,.13); N_=len(th)
_hp=headpt
def headpt(th,r,c,y,tilt): return _hp(th,r,c,by+(y-by)*SY if y>by-.12 else y,tilt)   # 모자는 이마 중간에 눌러 쓰고, 정수리에서 조금만 뜬다
def lathe(prof,wob=None):   # prof: (높이, 둘레 배율, 더하기)
    R=[]
    for i,(y,k,a) in enumerate(prof):
        rr=(r*k+a)*(1 if wob is None else 1+wob(th,i)); R.append(headpt(th,rr,c,by+y,tl))
    return tube(R)
hc=headpt(np.array([0.]),np.array([0.]),c,by,tl)[0]
def cap(y,k0=.0): return y
# 깃털 납작모: 낮고 넓은 천 모자 + 접힌 챙 + 깃털
pf=[(-.02,1,.02),(.12,1,.10),(.32,1.18,.18),(.62,1.34,.12),(.88,1.30,.0),(1.02,1.0,0),(1.06,.6,0),(1.08,.02,0)]
g1=lathe(pf,lambda t,i:.022*np.sin(t*14+i)*(1 if 2<=i<=6 else 0)); g1[0][:,0]+=np.maximum(0,g1[0][:,1]-hc[1]-.3)*-.25
br=lathe([(.02,1,.05),(.10,1,.34),(.24,1,.52),(.34,1,.50),(.22,1,.30),(.12,1,.08)],lambda t,i:.02*np.cos(t*6)*(i>0)); w.piece('hat_beret',join(g1,br))
def plume(p0,d,ln,bend,wd,n=46):
    t=np.linspace(0,1,n); P=np.array([p0+d*ln*x+bend*x*x for x in t]); g=[sweep(P,.028,n=5,taper=1-.8*t)]; T_=nrm(np.gradient(P,axis=0)); si=nrm(np.cross(T_,nrm(np.cross(d,bend))[None])); nm=nrm(np.cross(T_,si)); rs=np.random.RandomState(4)
    for sg in(-1,1):
        for i in range(2,n-1):
            x=t[i]; q=wd*np.sin(np.pi*min(1,x*.86+.13))**.6*rs.uniform(.85,1.12); R=[]
            for e in np.linspace(0,1,6):
                c=P[i]+si[i]*sg*q*e+T_[i]*q*.75*e**1.3+nm[i]*(-.16*q*e*e)+np.array([0,-.10*e*e*x,0]); w=.062*(1-.75*e)*ln/2.5; R.append([c-T_[i]*w,c+T_[i]*w])
            g.append(tube(np.array(R),close=False))
    return join(*g)
fa=headpt(np.array([1.0]),np.array([np.interp(1.0,th,r)+.40]),c,by+.22,tl)[0]; w.piece('hat_plume',plume(fa,nrm(np.array([.45,.62,-.55])),2.7,np.array([.35,-.35,-1.5]),.42))
def brooch(p,n_,r=.17):
    """장식 핀: 테두리 구슬 + 가운데 보석"""
    F=frame(n_,[0,1.,0]); mk=lambda o:o@np.array([F[:,2],F[:,1],F[:,0]]); g=[]; q=ell(np.zeros(3),np.array([r*.72,r*.72,r*.28]),14,7); g.append((mk(q[0])+p,q[1],q[2]))
    g.append(sweep([p+F[:,2]*np.sin(a)*r+F[:,1]*np.cos(a)*r for a in np.linspace(0,2*np.pi,18,endpoint=False)],.026,n=6,closed=True)); g+= [ell(p+F[:,2]*np.sin(a)*r*1.12+F[:,1]*np.cos(a)*r*1.12,np.array([.032]*3),6,5) for a in np.linspace(0,2*np.pi,8,endpoint=False)]; return join(*g)
w.piece('hat_pin',join(brooch(fa+np.array([.06,-.02,.06]),nrm(np.array([.75,.1,.55]))),sweep(headpt(th,r+.40,c,by+.06,tl)+np.stack([0*th,.035*np.sin(th*26),0*th],1),.022,n=5,closed=True)))
# 털모자(선원)
w.piece('hat_knit',join(lathe([(-.05,1,.07),(.10,1,.15),(.30,1,.15),(.42,1,.08)]),lathe([(.36,1,.05),(.7,1.0,.05),(1.05,.90,.04),(1.35,.66,.03),(1.52,.36,.02),(1.58,.02,0)],lambda t,i:.012*np.cos(t*30))))
# 챙 넓은 모자
w.piece('hat_wide',join(lathe([(-.02,1,1.75),(.02,1,1.80),(.06,1,1.72),(-.02,1,1.2),(-.05,1,.6),(.0,1,.12),(.06,1,.07),(.5,.98,.05),(1.0,.92,.02),(1.30,.80,0),(1.42,.62,0),(1.38,.36,0),(1.26,.02,0)],lambda t,i:(.05*np.cos(t*2+.6) if i<4 else (-.05*np.cos(t*2)-.02 if 8<=i<=11 else 0))))); q=lathe([(.05,1,.10),(.08,1,.15),(.32,1,.13),(.35,1,.07)]); bk=headpt(np.array([.9]),np.array([np.interp(.9,th,r)+.17]),c,by+.20,tl)[0]; bn=np.array([np.sin(.9),0,np.cos(.9)]); BF_=frame(bn,[0,1.,0]); w.piece('hat_band',q); w.piece('hat_buckle',sweep([bk+BF_[:,2]*x*.15+BF_[:,1]*y*.17 for x,y in((-1,-1),(1,-1),(1,1),(-1,1))],.026,n=6,closed=True)); w.piece('hat_edge',sweep(headpt(th,r+1.80,c,by+.03,tl)+np.stack([0*th,.0*th,0*th],1),.030,n=6,closed=True))
P_=[p for p in m.parts if p['name']=='hat_wide'][0]
# 두건: 매듭
k0=headpt(np.array([np.pi]),np.array([np.interp(np.pi,th,r)+.1]),c,by+.05,tl)[0]
w.piece('hat_bandana',join(lathe([(-.08,1,.02),(.05,1,.08),(.35,1,.07),(.75,.98,.05),(1.12,.82,.04),(1.36,.52,.03),(1.46,.02,0)],lambda t,i:.016*np.sin(t*5+i*1.3)+.012*np.sin(t*13-i*2.1)),sweep(headpt(th,r+.09,c,by-.02,tl),.045,.05,7,True),ell(k0,np.array([.2,.15,.15])),*[tube(np.array([[k0+np.array([sx*.17*(1+.5*t)+dx*t,-1.5*t,-.25*np.sin(t*2)]) for sx in(-1,0,1)] for t in np.linspace(0,1,8)]),close=False) for dx in(-.35,.35)]))
# 터번: 엇갈려 감은 천
g=[lathe([(.0,1,.05),(.6,1.02,.1),(1.1,.86,.05),(1.35,.4,0),(1.4,.02,0)])]
for i in range(9):
    a=(i%3-1)*.20*(-1 if i%2 else 1); y=.10+.13*i; k=1.04+.20*np.sin(np.pi*min(1,(i+1.2)/9))-.012*i*i*.35; pts=headpt(th,r*k+.12,c,by+y,tl); pts[:,1]+=np.sin(th+.5*i)*a*1.6; [g.append(sweep(pts+np.stack([np.sin(th)*(.05*f_-.03),(f_-.5)*.15+.015*np.sin(th*3+i+f_),np.cos(th)*(.05*f_-.03)],1),.10,.115,8,True)) for f_ in range(2)]
w.piece('hat_turban',join(*g)); tp_=headpt(np.array([0.]),np.array([np.interp(0,th,r)+.42]),c,by+.62,tl)[0]; w.piece('hat_gem',join(brooch(tp_,np.array([0,.15,1.]),.17),ell(tp_+np.array([0,-.27,.02]),np.array([.055,.085,.05]),10,7)))
# --- 동아시아 머리: 두피 위에 빗어 올린 머리 + 상투·쪽·댕기·촌마게
hcen=np.array([0,eye[1]+.62,c[1]]); HD=hd-hcen; hr=np.linalg.norm(HD,axis=1); hk=cKDTree(HD/hr[:,None])
def onhead(d,mg): q,ix=hk.query(d,k=5); return d*((hr[ix]*(1/(q+.02))).sum(-1)/(1/(q+.02)).sum(-1)+mg)[...,None]+hcen
TH=np.linspace(0,2*np.pi,72,endpoint=False); line=lambda t:np.radians(np.interp(np.abs((np.degrees(t)+180)%360-180),[0,14,30,46,60,72,82,90,99,110,125,155,180],[(86 if F_ else 87),86.5,85.5,87,92,101,119,126,117,125,135,142,143]))
def dirs(t,ph): return np.stack([np.sin(t)*np.sin(ph),np.cos(ph),np.cos(t)*np.sin(ph)],-1)
def scalp(mg=.075,shave=False,part=0.,vol=1.,loose=0):
    """두피 위 머리: 결을 따라 골이 지고, 이마선은 잔머리 가닥으로 흩어진다. part 가르마 깊이, vol 볼륨, loose 옆으로 흘러내린 가닥 수"""
    R=[]; rs=np.random.RandomState(7+int(part*10)+loose)
    for i,q in enumerate(np.linspace(1,.03,22)):
        ph=line(TH)*q; k=min(1,.30+i*.16); lift=mg*(0.10 if i==0 else k)+vol*(.085*np.sin(np.pi*min(1,i/15.))*(1+.35*np.cos(TH)))*(0 if shave else 1)
        groove=(.020*np.sin(TH*19+i*.30)+.012*np.sin(TH*41-i*.2))*(i>0)*min(1,i*.4); pt_d=part*np.exp(-(((TH+np.pi)%(2*np.pi)-np.pi)/.10)**2)*np.clip((i-1)/3.,0,1)*np.clip((14-i)/6.,0,1); R.append(onhead(dirs(TH,ph),lift+groove-pt_d*.10))
    P,u,F=tube(R,uvs=(1,1))
    if shave: F=[f for f in F if not (lambda d:(d[2]>-.42 and abs(d[0])<.50+.12*d[2] and d[1]>.12) or (d[2]>.25 and abs(d[0])<.62 and d[1]>-.35))(nrm(P[[a for a,_ in f]].mean(0)-hcen))]
    g=[(P,u*np.array([.35,1]),F)]
    if not shave:   # 이마선·귀 앞 잔머리: 살갗에서 시작해 머리 결로 빨려 든다
        for t0 in np.r_[np.linspace(-1.28,1.28,64)+rs.uniform(-.02,.02,64),np.linspace(1.9,4.38,22)+rs.uniform(-.04,.04,22)]:
            l0=float(line(np.array([t0]))[0]); e=rs.uniform(.015,.075) if abs(t0)<1.4 else rs.uniform(.02,.10); n=4; ts=t0+np.linspace(0,1,n)*rs.uniform(-.05,.05); ph=np.linspace(l0+e,l0*(.80 if abs(t0)<1.4 else .88),n); m_=np.interp(np.linspace(0,1,n),[0,.4,1],[.004,.030,mg*.95+.03]); g.append(sweep(onhead(dirs(ts,ph),m_),.036,.012,3,taper=np.array([.25,1,1,.6])))
        for j in range(loose):   # 옆머리 가닥: 관자놀이에서 턱까지 흐른다
            for sg in(-1,1):
                a0=sg*(1.16+.075*j+rs.uniform(-.02,.02)); st=onhead(dirs(np.array([a0]),np.array([line(np.array([a0]))[0]*.93])),mg*.9)[0]; ln=rs.uniform(.85,1.35); t=np.linspace(0,1,14); c_=np.stack([st[0]+sg*(.05*np.sin(np.pi*t)+.05*t),st[1]-ln*t,st[2]+.10*np.sin(np.pi*t*.9)-.10*t],1); fl_=onhead(nrm(c_-hcen),.035); inn=np.linalg.norm(c_-hcen,axis=1)<np.linalg.norm(fl_-hcen,axis=1); c_[inn]=fl_[inn]; g.append(sweep(c_,.034,.018,5,taper=np.linspace(1,.12,14)**.7))
    return join(*g)
top=lambda b,ph,mg:onhead(dirs(np.array([np.radians(b)]),np.array([np.radians(ph)])),mg)[0]
def knob(p,ax,ln,r,tp=.8,n=14):   # 상투: 빗어 올려 틀어 감고 끝을 말아 넣은 작은 방망이
    t=np.linspace(0,1,18); s1=nrm(np.cross(ax,np.array([.3,0,1.]))); s2=np.cross(ax,s1); prof=np.interp(t,[0,.10,.24,.42,.62,.80,.92,1],[1.18,.80,.74,.98,1.10,1.0,.66,.05]); core=sweep([p+ax*ln*x+s1*.03*np.sin(x*3) for x in t],r,r,16,taper=prof)
    tw=[]
    for j in range(3):   # 비스듬히 감긴 머리 타래
        a=2*np.pi*(t*1.15+j/3); q=np.interp(t,[0,.24,.62,.92,1],[.9,.66,1.0,.62,.1])*r; tw.append(sweep(p+ax*(ln*t)[:,None]*1.0+s1*(np.cos(a)*q)[:,None]+s2*(np.sin(a)*q)[:,None],.072,.060,8,taper=np.interp(t,[0,.2,.8,1],[.8,1,1,.3])))
    return join(core,*tw)
def knob_old(p,ax,ln,r,tp=.8,n=14):
    t=np.linspace(0,1,n); return sweep([p+ax*ln*x for x in t],r,r,12,taper=np.clip(np.sin(np.pi*np.clip(t*.86+.12,0,1))**.5,.05,1)*(1-.0*t))
def wrapt(p,ax,r,h=.07,k=3): 
    return join(*[sweep([p+ax*(i*h)+np.cross(ax,s1)*np.sin(a)*r+s1*np.cos(a)*r for a in np.linspace(0,2*np.pi,16,endpoint=False)],.045,n=6,closed=True) for i in range(k) for s1 in [nrm(np.cross(ax,np.array([.3,0,1.])))]])
def braid(p0,pts,r,turns): 
    p=np.array(pts); t=np.linspace(0,1,len(p)); g=[]
    for j in range(3):
        a=2*np.pi*(t*turns+j/3); g.append(sweep(p+np.stack([np.sin(a)*r*1.05,np.zeros(len(p)),np.sin(2*a)*r*.45],1)*(1-.45*t)[:,None],r*.78,r*.62,8,taper=1-.45*t))
    return join(*g)
SV=np.concatenate([TP,m.V[BVI][(m.V[BVI][:,1]>ny-1.2)]]); back=lambda y,mg:SV[(np.abs(SV[:,0])<.6)&(np.abs(SV[:,1]-y)<.5)][:,2].min()-mg
def fall(y1,mg,n=40):   # 뒤통수에서 등을 타고 내려오는 길
    a=top(180,112,.10); ys=np.linspace(a[1],y1,n); z=np.array([min(a[2],back(max(y,hem+.2),mg)) if y<ny+.1 else a[2]-.08*np.sin((a[1]-y)) for y in ys]); z=np.convolve(np.pad(z,4,'edge'),np.ones(9)/9,'valid'); return np.stack([np.zeros(n),ys,z],1)
U_=np.array([0,1.,0]); cr=top(180,16,.05); ax0=nrm(np.array([0,1,-.10]))
w.piece('hair_sangtu',join(scalp(loose=0),knob(cr-ax0*.05,ax0,.40,.20))); w.piece('tie_sangtu',join(wrapt(cr+ax0*.05,ax0,.135,h=.045,k=3),sweep([cr+ax0*.30+np.array([x,.02*x,.0]) for x in np.linspace(-.24,.24,8)],.022,n=6),ell(cr+ax0*.30+np.array([.26,.005,0]),np.array([.045]*3))))
def ringband(y0,y1,mg): return join(tube([headpt(th,r+mg-.10+e,c,by+y,tl) for y,e in ((y0,0),(y0,.05),(y1,.05),(y1,0))]))
w.piece('manggeon',tube([onhead(dirs(TH,line(TH)*q),mg) for q,mg in ((1.0,.02),(1.0,.085),(.86,.10),(.72,.10),(.70,.07))]))
cb=top(180,30,.04); axb=nrm(np.array([0,.80,-.6])); w.piece('hair_ming',join(scalp(vol=.9),ell(cb+axb*.20,np.array([.36,.30,.34]),16,10))); w.piece('tie_ming',join(wrapt(cb+axb*.02,axb,.27,k=2),sweep([cb+axb*.22+np.array([x,.05*x,0]) for x in np.linspace(-.85,.75,8)],.035,n=6,taper=np.linspace(1,.6,8)),ell(cb+axb*.22+np.array([-.88,-.05,0]),np.array([.07]*3))))
bb=[top(sg*118,38,.10) for sg in(-1,1)]; w.piece('hair_ssang',join(scalp(part=.8,vol=1.1,loose=2),*[ell(p+np.array([np.sign(p[0])*.13,.13,0]),np.array([.33,.31,.33]),16,10) for p in bb])); w.piece('tie_ssang',join(*[wrapt(p,nrm(np.array([np.sign(p[0]),.9,0])),.24,k=2) for p in bb]))
jk=top(180,42,.05); kn=[jk+np.array([0,.02,-.12]),jk+np.array([0,.10,-.20]),jk+np.array([0,.19,-.02]),jk+np.array([0,.25,.28]),jk+np.array([0,.29,.60]),jk+np.array([0,.28,.80])]; ks=np.array([np.array([np.interp(x,range(6),[k[i] for k in kn]) for i in range(3)]) for x in np.linspace(0,5,20)])
w.piece('hair_chonmage',join(scalp(shave=True),sweep(ks,.14,.10,10,taper=np.linspace(1,.85,20)))); w.piece('tie_chonmage',wrapt(jk+np.array([0,.10,-.15]),U_,.15,k=2))
pt_=top(180,48,.06); pl=[pt_+np.array([0,.10*np.sin(np.pi*t)-2.6*t**1.5,-.55*np.sin(np.pi*min(1,t*1.1))**.7]) for t in np.linspace(0,1,24)]; w.piece('hair_sohatsu',join(scalp(vol=1.1,loose=2),*[sweep(np.array(pl)+np.array([dx,0,dz])*np.linspace(.3,1.5,24)[:,None],.13,.11,8,taper=np.clip(np.linspace(1.1,.25,24),0,1)) for dx,dz in((0,0),(.12,.03),(-.12,.03),(0,-.10))])); w.piece('tie_sohatsu',wrapt(pt_+np.array([0,.03,-.06]),nrm(np.array([0,.2,-1])),.16))
fd=fall(yb+.4,.16,46); w.piece('hair_daenggi',join(scalp(part=1.,vol=1.0,loose=1),braid(None,fd,.17,7))); e=fd[-1]; w.piece('tie_daenggi',join(wrapt(e+np.array([0,.05,0]),U_,.13),*[tube(np.array([[e+np.array([sx*.15*(1+.3*t)+dx*t,-1.5*t,-.05*np.sin(t*3)]) for sx in(-1,0,1)] for t in np.linspace(0,1,8)]),close=False) for dx in(-.14,.14)]))
nb=top(180,118,.10); w.piece('hair_jjok',join(scalp(part=1.,vol=1.25,loose=2),ell(nb+np.array([0,0,-.16]),np.array([.44,.29,.27]),18,10))); w.piece('tie_jjok',join(sweep([nb+np.array([x,.03*x,-.17]) for x in np.linspace(-.85,.80,10)],.045,n=8,taper=np.linspace(1.1,.7,10)),ell(nb+np.array([-.92,-.03,-.17]),np.array([.10,.08,.08]))))
fl=fall(hem+.2,.12,46); w.piece('hair_suihatsu',join(scalp(part=.6,vol=1.3,loose=3),tube(np.array([[p+np.array([x*(.16+.42*min(1,i/20)*(1-.25*i/46)),0,-.10*(1-x*x)]) for x in np.linspace(-1,1,9)]+[p+np.array([x*(.16+.42*min(1,i/20)*(1-.25*i/46)),0,.0]) for x in np.linspace(.8,-.8,7)] for i,p in enumerate(fl)])))); w.piece('tie_suihatsu',wrapt(fl[13]+np.array([0,0,-.03]),U_,.30,k=2))
# 갓: 원통 모정 + 넓은 양태 + 끈 / 사방건: 네모난 건
w.piece('hat_gat',join(lathe([(.42,1,1.30),(.46,1,1.32),(.52,1,.70),(.55,.93,.02),(1.1,.84,0),(2.05,.76,-.02),(2.12,.70,0),(2.10,.02,0)]))); 
cj=m.V[BVI][(np.abs(m.V[BVI][:,0])<.15)&(W[BVI][:,JI['head']]>.5)]; ch_=cj[np.argmin(cj[:,1])]; g=[]
for sg in(-1,1): s0=headpt(np.array([sg*1.45]),np.array([np.interp((sg*1.45)%(2*np.pi),th,r)+.05]),c,by+.42,tl)[0]; g.append(sweep([s0*(1-t)+np.array([0,ch_[1]-.10,ch_[2]-.28])*t+np.array([sg*.14*np.sin(np.pi*t),0,0]) for t in np.linspace(0,1,14)],.028,n=6))
w.piece('gat_string',join(*g)); bd=[]
for sg in(-1,1):
    s0=headpt(np.array([sg*1.45]),np.array([np.interp((sg*1.45)%(2*np.pi),th,r)+.05]),c,by+.42,tl)[0]; e0=np.array([0,ch_[1]-.10,ch_[2]-.28])
    for t in np.linspace(.12,.97,15): bd.append(ell(s0*(1-t)+e0*t+np.array([sg*(.14*np.sin(np.pi*t)+.03),-.02,.05]),np.array([.055,.062,.055]),8,6))
w.piece('gat_beads',join(*bd)); w.piece('gat_band',join(lathe([(.50,.95,.10),(.52,.95,.13),(.70,.92,.11),(.72,.92,.07)]),sweep(headpt(th,r+1.31,c,by+.46,tl),.022,n=5,closed=True)))
sq=lambda t:1+.24*np.abs(np.sin(t*2))**1.5
w.piece('hat_square',tube([headpt(th+np.pi/4*0,(r*1.0+a)*(1+(sq(th)-1)*q),c,by+y,tl*.6) for y,a,q in ((.12,.05,0),(.14,.10,0),(.55,.08,.5),(1.15,-.02,1),(1.5,-.06,1),(1.52,-.14,1),(1.25,-.5,1),(1.22,-.9,.5))]+[headpt(th,r*.02,c,by+1.22,tl)]))
# --- 나라 특징 조각: 접은 흰 깃 / 어깨옷(일본) / 십자 목걸이
nq=np.concatenate([TP[TP[:,1]>ny-.9],m.V[BVI][(m.V[BVI][:,1]>ny-.7)&(m.V[BVI][:,1]<ny+.5)&(np.abs(m.V[BVI][:,0])<.9)]]); nh=m.V[BVI][(m.V[BVI][:,1]>ny-.1)&(m.V[BVI][:,1]<ny+.25)&(np.abs(m.V[BVI][:,0])<.9)]; HN=Hull(nh); rn,cn=HN.ring(ny+.08,.05,h=.3); tn=HN.th
gp=lambda t:np.clip(1-np.exp(-(np.minimum(t,2*np.pi-t)/.32)**2),0,1)   # 앞이 벌어진 정도
R=[np.stack([cn[0]+np.sin(tn)*(rn+a),ny+y-.25*np.maximum(0,np.cos(tn))*(1+b*.5)-b*.10*np.cos(tn*2),cn[1]+np.cos(tn)*(rn+a)],1) for a,y,b in ((.0,-.05,0),(.02,.16,0),(.07,.21,0),(.18,.13,.3),(.34,-.04,.8),(.38,-.11,1),(.33,-.13,1))]
sf=cKDTree(TP); R=np.array(R)
for i in range(3,7):
    d,ix=sf.query(R[i],k=5); q=TP[ix].mean(1); n_=nrm(TN[ix].mean(1)); h=((R[i]-q)*n_).sum(1); R[i]+=n_*np.maximum(0,.13-h)[:,None]
w.piece('collar',tube(R))
x0=ch0=None
# --- 장신구
ear=target('ears/l-ear-lobe-incr'); L=m.V[np.argmax(np.linalg.norm(ear,axis=1))]; g=[]
for sx in (1,-1):
    e=L*np.array([sx,1,1])+np.array([sx*.03,-.10,0]); g.append(sweep([e+np.array([.02*sx,.11*np.cos(a),.11*np.sin(a)]) for a in np.linspace(0,2*np.pi,16,endpoint=False)],.018,n=6,closed=True))
w.piece('earring',join(*g))
nr,nc=Hull(np.concatenate([TP[TP[:,1]>ny-1.6],m.V[BVI][(m.V[BVI][:,1]>ny-1.4)&(m.V[BVI][:,1]<ny+.2)&(np.abs(m.V[BVI][:,0])<1.2)]])).ring(ny-.35,.05,h=.3); th2=w.trunk.th; ch=[]
for t,q in zip(th2,nr):
    f=max(0,np.cos(t)); p=np.array([nc[0]+np.sin(t)*q,ny-.30-1.9*f**2.2,nc[1]+np.cos(t)*q]); 
    if f>.05: z=front(p[0],p[1])[2]; p[2]=max(p[2],z+.12) if f>.45 else p[2]+.06
    ch.append(p)
ch=np.array(ch); cx=lambda p:join(rbox(p+np.array([0,-.22,.04]),np.array([.045,.24,.03]),6,12,6),rbox(p+np.array([0,-.15,.04]),np.array([.15,.045,.03]),6,12,6)); w.piece('cross',join(sweep(ch,.028,n=6,closed=True),cx(ch[0]))); w.piece('necklace',join(sweep(ch,.035,n=6,closed=True),ell(ch[0]+np.array([0,-.14,.03]),np.array([.15,.17,.045]))))
ec=eye+np.array([.0,.02,.20]); rows=[[ec+np.array([np.cos(a)*q*.27,np.sin(a)*q*.24-.03*q,.10*(1-q*q)-.05]) for a in np.linspace(0,2*np.pi,20,endpoint=False)] for q in (1,.7,.35,.02)]
t3,r3,c3=headring(m,w,eye[1]+.28,.02,.10); st=headpt(t3,r3,c3,eye[1]+.24,.02); st[:,1]+=-.18*np.sin(t3); w.piece('eyepatch',join(tube(rows),sweep(st,.02,.05,6,True)))
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'work.py')).read())   # 나라별 일옷·모자·수염·신발
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'eastern.py')).read())   # 동아시아 옷 재단
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'artwear.py')).read())   # GPT 원화로 재단한 옷
# 모자가 머리카락을 가리는 선: 머리카락 정점에 '모자 밑단에서 얼마나 위인가'를 적어 둔다
GONE=set('dopo_band_skirt dopo_skirt git git_l git_s git_s_in git_x git_x_in goreum goreum_knot goreum_l goreum_skirt goreumx_knot goreumx_skirt jeo_short kimono_band_skirt kimono_skirt norigae obi peplum_skirt sash_knot sash_skirt seop_s seop_x sl_dopo_cuff_skirt sl_dopo_skirt sl_hanbok_cuff_skirt sl_hanbok_skirt sl_happi_cuff_skirt sl_happi_skirt sl_kimono_cuff_skirt sl_kimono_skirt sl_work_cuff_skirt sl_work_skirt sulti'.split())   # 깃 있는 옛 동양 옷: 2026-12-27 활동복으로 갈아 치움
for p in m.parts:
    if p['name'].startswith(('hair_','tie_')): v=p['p']/S+np.array([0,m.gy,0]); p['uv2']=np.stack([v[:,1]-(by+(v[:,2]-c[1])*tl),np.zeros(len(v))],1)
O=lambda sp=1:('once',sp); L=lambda a,b:('loop',a,b)
# --- 뼈 무게 옮기기: 겉옷은 바로 아래 옷과 똑같이 움직여야 뚫리지 않는다
# --- 다른 제작자가 만든 옷: src/<조각>_<m|f>.obj (단위 m, glb 와 같은 좌표) 가 있으면 그 조각을 바꿔 끼운다
DONOR={'breeches':'hose','shirt':'doublet','pirate_shirt':'doublet','gambeson':'doublet'}   # 새 조각은 어느 옷처럼 움직이나
for f_ in sorted(glob.glob(os.path.join(os.environ.get('PEOPLE_SRC',os.path.join(os.path.dirname(os.path.abspath(__file__)),'src')),f'*_{sex}.obj'))):
    if 'breeches' in f_: continue   # 무릎에서 턱이 져 반바지를 덧입은 듯 보였다 → 이어진 바지(tailor)로 대신한다
    nm=os.path.basename(f_)[:-6]; v_,t_,q_,_=load_obj(f_); v_=(v_+np.array([0,m.gy*S,0]))/S; have=[p['name'] for p in m.parts]; new_=nm not in have; i_=have.index(DONOR.get(nm,'doublet') if new_ else nm); old=m.parts[i_]; m.add(nm,v_,t_,q_); new=m.parts.pop()
    kd_=cKDTree(old['p']); d_,ix_=kd_.query(new['p'],k=4); w_=1/(d_+.004)**2; w_/=w_.sum(1,keepdims=True); new['W']=(old['W'][ix_]*w_[:,:,None]).sum(1); m.parts.__setitem__(i_,new) if not new_ else m.parts.append(new); print('바꿔 끼움',nm,len(new['p']))   # 뼈 무게는 바꾸기 전 옷에서 옮긴다
PN={p['name']:p for p in m.parts}
def follow(names,src,keep=0.):
    P_=np.concatenate([PN[x]['p'] for x in src]); W_=np.concatenate([PN[x]['W'] for x in src]); kd_=cKDTree(P_)
    for x in names:
        d_,ix_=kd_.query(PN[x]['p'],k=6); w_=1/(d_+.006)**2; w_/=w_.sum(1,keepdims=True); PN[x]['W']=(W_[ix_]*w_[:,:,None]).sum(1)*(1-keep)+PN[x]['W']*keep
follow(['shawl','shawl_trim'],['doublet']); follow(['git_l'],['loose_top']); follow(['leg_wrap'],['hose']) if False else None
follow(['jerkin','jerkin_trim','buttons','coat','coat_trim','caftan','caftan_trim','git','necklace','cross'],['doublet'])
follow(['belt','buckle','sash'],['doublet','hose']); follow(['boot_cuff','boot_strap','boot_buckle'],['boots_tall']); follow(['shoe_strap','shoe_buckle'],['shoes_low'])
m_arm=[JI[x] for x in JI if 'upperarm' in x or 'lowerarm' in x or 'clavicle' in x]; m_arm=[JI[x] for x in JI if 'upperarm' in x or 'lowerarm' in x]
# --- 겉에 덮여 안 보이는 천은 따로 떼어, 겉옷을 입으면 숨긴다(어떤 동작에서도 뚫고 나오지 않는다)
def cut(nm,new,fn):
    i_=[p['name'] for p in m.parts].index(nm); p=m.parts[i_]; c_=p['p'][p['t']].mean(1); h_=fn(c_,p['W'][p['t']].mean(1)); 
    for k_,mask in ((nm,~h_),(new,h_)):
        t_=p['t'][mask]; u_,inv=np.unique(t_,return_inverse=True); q={k:(v[u_] if isinstance(v,np.ndarray) and len(v)==len(p['p']) and k!='t' else v) for k,v in p.items()}; q['t']=inv.reshape(-1,3); q['name']=k_
        if k_==nm: m.parts[i_]=q
        else: m.parts.append(q)
def tailor(nm,boot):
    """바지 다듬기: 삼각형을 잘게 나누고, 허벅지 여유 → 무릎까지 이어지는 부드러운 선, 가랑이·오금 주름, 부츠 속은 살짝 조인다"""
    i_=[p['name'] for p in m.parts].index(nm); p=dict(m.parts[i_]); t_=p['t']; n0=len(p['p']); e=np.sort(np.concatenate([t_[:,[0,1]],t_[:,[1,2]],t_[:,[2,0]]]),1); ue,inv=np.unique(e,axis=0,return_inverse=True); inv=inv.reshape(-1); F3=len(t_); ab,bc,ca=[n0+inv[k*F3:(k+1)*F3] for k in range(3)]
    p={k:(np.concatenate([v,v[ue[:,0]] if v.dtype.kind in 'iu' or k=='w' else (v[ue[:,0]]+v[ue[:,1]])/2]) if isinstance(v,np.ndarray) and len(v)==n0 and k!='t' else v) for k,v in p.items()}; p['t']=np.concatenate([np.stack([t_[:,0],ab,ca],1),np.stack([ab,t_[:,1],bc],1),np.stack([ca,bc,t_[:,2]],1),np.stack([ab,bc,ca],1)])
    P_=p['p']; _,wi=np.unique(np.round(P_*1e4).astype(int),axis=0,return_inverse=True); wi=wi.reshape(-1); nw=wi.max()+1
    def nor(P):
        fn_=np.cross(P[p['t'][:,1]]-P[p['t'][:,0]],P[p['t'][:,2]]-P[p['t'][:,0]]); a=np.zeros((nw,3)); [np.add.at(a,wi[p['t'][:,k]],fn_) for k in range(3)]; return nrm(a)[wi]
    # 라플라스로 근육 골을 천처럼 메운다
    ew=np.unique(np.sort(np.stack([wi[p['t'][:,[0,1,2]]].ravel(),wi[p['t'][:,[1,2,0]]].ravel()],1),1),axis=0); Q=np.zeros((nw,3)); Q[wi]=P_; deg=np.zeros(nw); np.add.at(deg,ew.ravel(),1); cnt=np.bincount(np.unique(np.sort(np.stack([p['t'][:,[0,1,2]].ravel(),p['t'][:,[1,2,0]].ravel()],1),1),axis=0).ravel(),minlength=len(P_)); Q0=Q.copy()
    ec,ei=np.unique(np.sort(wi[np.concatenate([p['t'][:,[0,1]],p['t'][:,[1,2]],p['t'][:,[2,0]]])],1),axis=0,return_counts=True); rim=np.zeros(nw,bool); rim[ec[ei==1].ravel()]=True
    for it in range(24):
        a=np.zeros((nw,3)); np.add.at(a,ew[:,0],Q[ew[:,1]]); np.add.at(a,ew[:,1],Q[ew[:,0]]); a/=np.maximum(deg,1)[:,None]; Q=np.where(rim[:,None],Q0,Q+(a-Q)*(.5 if it%2==0 else -.47))
    P_=Q[wi]; N_=nor(P_); y=P_[:,1]; x=P_[:,0]; z=P_[:,2]; kn=boot+(P_[:,1].max()-boot)*.28; cr=boot+(P_[:,1].max()-boot)*.66; g=lambda c,w:np.exp(-((y-c)/w)**2); sd=np.sign(x); ang=np.arctan2(z-np.median(z),np.abs(x)-np.median(np.abs(x)))
    ease=.007*g((kn+cr)/2+.05,.17)+.003*g(kn,.10)
    fold=.0042*g(kn,.075)*np.clip(.55-np.sin(ang)*.75,0,1)*np.sin(y*150+ang*1.6+sd*.7+np.sin(ang*2.3)*1.1)+.0036*g(cr,.10)*np.clip(np.cos(ang*.5),0,1)*np.sin(y*78-np.abs(x)*66+z*24+sd*.9)+.0026*g((kn+cr)/2,.16)*np.sin(ang*4+y*17+sd*1.3)*np.clip(1.2-np.abs(y-(kn+cr)/2)*4,0,1)
    tuck=np.clip((boot+.034-y)/.034,0,1); P_=P_+N_*(ease+fold*1.15-.021*tuck)[:,None]; p['p']=P_; p['n']=nor(P_); m.parts[i_]=p; print('바지',nm,len(P_))
tailor('hose',next(p for p in m.parts if p['name']=='boots_tall')['p'][:,1].max())
btop=next(p for p in m.parts if p['name']=='boots_tall')['p'][:,1].max(); cut('hose','hose_low',lambda c,w:c[:,1]<btop-.035)
jb=next(p for p in m.parts if p['name']=='jerkin')['p'][:,1]; cut('doublet','doublet_in',lambda c,w:(w[:,m_arm].sum(1)<.18)&(c[:,1]>jb.min()+.035)&(c[:,1]<jb.max()-.085))
clips={'idle':(('82_08',(300,1020),False) if not F_ else ('113_21',(420,1140),False)),'walk':('07_01' if not F_ else '104_02',None,True),'run':('35_17' if not F_ else '09_01',None,True),
 'jump':('13_39',(118,300),O()),'leap':('13_11',(185,340),O()),'duck':('77_09',(170,430),O(1.6)),
 'guard':('02_07',(1040,1420),L(1.2,2.6)),'slash1':('02_08',(200,330),O(1.1)),'slash2':('02_08',(545,690),O(1.1)),'slash3':('02_08',(740,900),O(1.1)),'thrust':('02_09',(150,345),O(1.3)),'aim':('79_86',(225,560),O(1.3)),
 'fish_cast':('79_34',(110,340),O()),'fish_reel':('79_34',(350,680),L(1.5,2.6)),'chop':('79_01',(50,350),L(1.2,2.3)),'dig':('79_04',(180,880),L(1.9,3.4)),'hammer':('62_07',(330,850),L(.5,1.5)),'saw':('62_03',(480,1200),L(.5,1.6)),
 'row':('79_95',(110,860),L(1.5,3.2)),'sweep':('13_23',(400,3800),L(1.0,2.6)),'rope':('62_21',(400,2100),L(1.0,2.6)),'cook':('79_10',(110,650),L(.6,2.0)),'plant':('79_26',(110,960),O(1.3)),'pickup':('26_09',(40,480),O(1.3)),
 'drink':('13_09',(110,1080),O(1.8)),'climb':('13_33',(300,760),L(1.8,3.4)),'push':('81_06',(560,1260),True)}
m_=m; import pickle; pickle.dump([{k:p[k] for k in('name','p','n','t','W')} for p in m.parts],open(f'parts_{sex}.pkl','wb'))
m.parts=[p for p in m.parts if p['name'] not in GONE]
i=m.glb(f'{OUT}/human_{sex}.glb',clips); gf=OUT+'/gait.json'; g=json.load(open(gf)) if os.path.exists(gf) else {}; g[sex]=i; json.dump(g,open(gf,'w'),indent=1)
print({p['name']:len(p['t']) for p in m.parts}); print(os.path.getsize(f'{OUT}/human_{sex}.glb')/1e6)

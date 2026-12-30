# human.py 안에서 실행: 동아시아 옷 재단(단위 dm). 몸판 + 겹친 앞섶 + 깃·동정 + 고름 + 통소매(배래) + 주름치마·자락을 따로 만든다.
# 이름이 _skirt 로 끝나는 조각은 게임에서 바람·움직임에 펄럭인다. v(주름 방향 uv) = 매달린 길이 × 0.5
lt=[p for p in m.parts if p['name']=='loose_top'][0]; JP=np.array(kL.data); JN=nL; JW=(W[dc_.b]*np.maximum(np.where(np.abs(dc_.w).sum(1,keepdims=True)>0,dc_.w,0),0)[:,:,None]).sum(1); JW/=np.maximum(JW.sum(1,keepdims=True),1e-6)
def nearW(P,k=6): d,ix=kL.query(P,k=k); q=1/(d+.05)**2; q/=q.sum(1,keepdims=True); return (JW[ix]*q[:,:,None]).sum(1)
def out(P,mg):   # 저고리 겉으로 mg 만큼 띄운다
    d,ix=kL.query(P,k=5); n_=nrm(JN[ix].mean(1)); h=((P-JP[ix].mean(1))*n_).sum(1); return P+n_*(mg-h)[:,None]
def band(pts,wd,mg,rows=3,edge=.06,wt=None):   # 겉에 붙는 도톰한 띠(가장자리가 꺾여 두께가 보인다). wd = 반폭(수 또는 목록)
    pts=np.array(pts,float); t=nrm(np.gradient(pts,axis=0)); wd=np.broadcast_to(np.array(wd,float),(len(pts),)); R=[]
    for i,p in enumerate(pts):
        d,ix=kL.query(p,k=6); n_=nrm(JN[ix].mean(0)); s=nrm(np.cross(n_,t[i])); q=[]
        for e in(-1.0,-.98,0,.98,1.0): q.append(p+s*wd[i]*e)
        q=out(np.array(q),mg); q[0]-=nrm(JN[ix].mean(0))*edge; q[-1]-=nrm(JN[ix].mean(0))*edge; R.append(q)
    return tube(np.array(R),close=False,uvs=(.5,.5))
def surf(x,y):   # 저고리 앞면 자리
    f_=JP[:,2]>0; d=np.hypot((JP[f_,0]-x),(JP[f_,1]-y)); ix=np.argsort(d)[:8]; q=1/(d[ix]+.05); return np.array([x,y,(JP[f_][ix,2]*q).sum()/q.sum()])
sm3_=lambda x:x*x*(3-2*x)
# --- 몸판: 소매를 떼어낸 저고리. 짧은 것(여자 저고리)·허리까지 온 것
armT_=[JI[x] for x in JI if "upperarm" in x or "lowerarm" in x or "hand" in x]; armW=JW[:,armT_].sum(1)
bust=ny-2.55
def bodice(nm,y0):
    F=[q for q in dc_.f if armW[[a for a,_ in q]].mean()<.62 and JP[[a for a,_ in q]][:,1].mean()>y0]; F=w.smooth_edge(JP,F,y0) if y0>hem+.3 else F; m.add(nm,JP,dc_.vt,F,dc_.b,np.where(np.abs(dc_.w).sum(1,keepdims=True)>0,dc_.w,0))
bodice('jeo_long',hem-.5); bodice('jeo_short',bust-.25)
# --- 깃: 목 뒤에서 내려와 왼쪽이 오른쪽을 덮는다. 안쪽 흰 동정이 따로 보인다
nkc=np.array([0,0,TP[TP[:,1]>ny-.4][:,2].mean()]); NR=np.abs(TP[TP[:,1]>ny-.35][:,0]).max()
def collar(ex,ey,sg,n=30):   # sg=+1 왼섶(겉) → 오른쪽 허리로 내려간다. 목 뒤 중심 → 옆목 → 앞
    P_=[]
    for t in np.linspace(0,1,n):
        if t<.34: a=np.pi-(t/.34)*np.pi*.60; P_.append(np.array([sg*np.sin(a)*NR*.98,ny-.02-.30*(1-np.cos(np.pi-a))*.5,nkc[2]+np.cos(a)*NR*.92]))
        else:
            u=(t-.34)/.66; a=np.pi*.40; p0=np.array([sg*np.sin(a)*NR*.98,0]); y0=ny-.02-.30*(1-np.cos(np.pi-a))*.5; x=p0[0]*(1-u)+ex*u; y=y0+(ey-y0)*u; s=surf(x,y); z0=nkc[2]+np.cos(a)*NR*.92; k=min(1,u*3.2); P_.append(np.array([x,y,z0*(1-k)+s[2]*k]))
    return np.array(P_)
def necks(nm,ex,ey,wd,white,ends=None):
    o=collar(ex,ey,1); i_=collar(-ex*.55,ey+(ny-ey)*.42,-1); g=band(i_,wd,.07); g2=band(o,wd,.17); w.piece(nm,join(g,g2),np.concatenate([nearW(g[0]),nearW(g2[0])]))
    # 동정: 깃 안쪽 가장자리의 흰 덧깃
    def inner(c,mg): t=nrm(np.gradient(c,axis=0)); d,ix=kL.query(c,k=6); s=nrm(np.cross(nrm(JN[ix].mean(1)),t)); up=np.sign((s@np.array([0,1.,0])).mean() or 1); return band((c+s*up*wd*.86)[:int(len(c)*.80)],wd*.36,mg)
    if white: a_=inner(i_,.12); b_=inner(o,.22); w.piece(nm+'_in',join(a_,b_),np.concatenate([nearW(a_[0]),nearW(b_[0])]))
    return o
oS=necks('git_s',-NR*1.05,bust+.10,.30,True); oL=necks('git_x',-NR*1.75,yb+.55,.34,True)
# 겉섶 선: 깃 끝에서 아랫단까지 이어지는 앞자락 모서리
def placket(nm,o,y1,x1,mg=.15):
    e=o[-1]; P_=np.array([surf(e[0]*(1-t)+x1*t,e[1]+(y1-e[1])*t) for t in np.linspace(0,1,10)]); g=band(P_,.09,mg,edge=.10); w.piece(nm,g,nearW(g[0]))
placket('seop_s',oS,bust-.28,-NR*1.15); placket('seop_x',oL,hem-.05,-NR*1.9)
# --- 고름: 매듭 + 긴 두 가닥(펄럭임)
def ribbon(nm,kp,ls,wd,knot=True):
    g=[]; wt=[]
    if knot: q=join(ell(kp,np.array([.17,.15,.12])),ell(kp+np.array([.26,.03,-.01]),np.array([.24,.13,.07])),ell(kp+np.array([-.18,.08,-.02]),np.array([.15,.11,.07]))); w.piece(nm.replace('_skirt','_knot'),q,nearW(q[0]))
    for dx,ln in ls:
        R=[]
        for t in np.linspace(0,1,18):
            c=kp+np.array([dx*t,-ln*t,0]); s=surf(c[0],max(c[1],hem)); c[2]=max(kp[2]-.02,s[2]+.14)+.10*np.sin(t*7+dx*3)*t+.10*t; tw=.22*np.sin(t*5+dx*5)*t; hw_=wd*(1+.18*t); R.append(np.array([c+np.array([sx*hw_*np.cos(tw),0,sx*hw_*np.sin(tw)]) for sx in(-1,-.33,.33,1)]))
        q=tube(np.array(R),close=False,uvs=(.5,.5)); P_,u_,F_q=q; g.append(q); b0=nearW(np.tile(kp,(len(P_),1))); wt.append(b0)
    w.piece(nm,join(*g),np.concatenate(wt))
kS_=oS[-1]+np.array([0,.02,.20]); ribbon('goreum_skirt',kS_,((.30,3.6),(-.12,2.9)),.17); kX_=oL[-1]+np.array([.02,.05,.22]); ribbon('goreumx_skirt',kX_,((.28,3.2),(-.12,2.6)),.16)
# --- 소매: 팔을 따라가는 통 + 뒤·아래로 늘어지는 배래
def jpos(k): return m.V[list(JV[k])].mean(0)
def arm_pts(sd): return jpos(f'joint-{sd}-shoulder'),jpos(f'joint-{sd}-elbow'),jpos(f'joint-{sd}-hand')
def sleeve(nm,prof,t1=1.0,cuff=None,rows=22):
    G_=[];WT=[];GC=[];WC=[]
    for sd,sg in(('l',1),('r',-1)):
        S_,E_,H_=arm_pts(sd); a1=np.linalg.norm(E_-S_); a2=np.linalg.norm(H_-E_); L_=a1+a2; up=nrm(E_-S_); lo=nrm(H_-E_); s0=S_-up*.55+np.array([-sg*.15,.02,0]); R=[];wt=[];V_=[]
        for i in range(rows):
            t=i/(rows-1)*t1; l=t*L_; k=1/(1+np.exp(-(l-a1)*3.0)); c=(S_+up*l)*(1-k)+(E_+lo*(l-a1))*k; ax=nrm(up*(1-k)+lo*k); 
            if t<.10: c=c*(t/.10)+s0*(1-t/.10)
            D=np.array([0,-.30,-.95]); D=nrm(D-ax*(D@ax)); X=nrm(np.cross(ax,D)); r,dr=prof(t/t1); n_=24; ph=np.linspace(0,2*np.pi,n_,endpoint=False); sn,cs=np.sin(ph),np.cos(ph); dn=np.maximum(sn,0)**1.25; wx=r*(1-.42*dn*min(1,dr/1.0)); wv=.05*np.cos(t*22+ph)*min(1,dr)
            R.append(c+X*(cs*wx+wv*dn)[:,None]+D*(sn*r+dn*dr)[:,None]); V_.append(dn*dr*.5)
            q=np.zeros((n_,W.shape[1])); q[:,JI['lowerarm_'+sd]]=k; q[:,JI['upperarm_'+sd]]=1-k; b=np.clip(1-t/.16,0,1); wt.append(q*(1-b)+nearW(R[-1])*b)
        P_,u_,F_=tube(np.array(R),uvs=(.5,.5)); V_=np.array(V_); u_=np.array([[i*.5*L_/rows,V_[i,j%24]] for i in range(rows) for j in range(25)]); 
        if cuff:   # 끝동·소매 끝 테: 마지막 줄들을 떼어 다른 천으로
            c0=int(rows*(1-cuff)); split_=lambda a,b:[q for q in F_ if a<=min(x for x,_ in q)//24<b]; G_.append((P_,u_,split_(0,c0))); GC.append((P_,u_,split_(c0,rows))); WC.append(np.concatenate(wt))
        else: G_.append((P_,u_,F_))
        WT.append(np.concatenate(wt))
    def put_(nm_,G,Wt):
        for a in range(len(G)):   # 안 쓰는 점 버리기
            P_,u_,F_=G[a]; us=sorted({x for q in F_ for x,_ in q}); ma={x:i for i,x in enumerate(us)}; G[a]=(P_[us],u_,[[(ma[x],y) for x,y in q] for q in F_]); Wt[a]=Wt[a][us]
        w.piece(nm_,join(*G),np.concatenate(Wt))
    put_(nm+'_skirt',G_,WT)
    if cuff: put_(nm+'_cuff_skirt',GC,WC)
bump=lambda t,a,b,c:np.interp(t,[0,a,b,1],c)
sleeve('sl_hanbok',lambda t:(bump(t,.2,.6,[.92,.74,.62,.44]),.95*np.sin(np.pi*np.clip((t-.05)/1.02,0,1))**1.2),1.03,.16)   # 한복 배래: 가운데가 불룩, 끝동
sleeve('sl_work',lambda t:(bump(t,.2,.6,[.90,.72,.60,.46]),.30*np.sin(np.pi*np.clip(t,0,1))),1.0,.10)                              # 일옷: 좁은 소매
sleeve('sl_dopo',lambda t:(bump(t,.2,.6,[.94,.76,.66,.62]),2.5*sm3_(np.clip((t-.18)/.82,0,1))),1.06,.07,26)                        # 도포·한푸: 끝으로 갈수록 넓게
sleeve('sl_kimono',lambda t:(bump(t,.2,.6,[.94,.76,.68,.62]),2.6*np.clip((t-.30)/.07,0,1) if F_ else 1.55*np.clip((t-.30)/.07,0,1)),1.0,.05,30)   # 기모노: 네모난 소매
sleeve('sl_happi',lambda t:(bump(t,.2,.6,[.94,.80,.76,.74]),.55*np.clip((t-.2)/.2,0,1)),.72,.09)                                    # 한텐: 짧은 소매
# --- 치마·자락
ank=jpos('joint-l-ankle')[1]
def cloth(nm,y0,y1,mg,flare,pleat=0,amp=.0,lap=None,rows=22,hemband=None,sag=0.,n=132,cut_=None,top_=None):
    """y0→y1 로 내려오는 통. pleat = 또렷한 맞주름 수, lap = (겉자락 끝 각, 겹침 각) 이면 앞이 엇갈려 겹친다, cut_ = 옆트임"""
    H=Hull(w.trunk.P,108); c0=H.c(min(y0,yb+.4))[0]; R=[];last=None; thx=np.append(H.th,2*np.pi)
    for i in range(rows):
        t=i/(rows-1); y=y0+(y1-y0)*t; r,_=H.ring(max(y,w.trunk.P[:,1].min()+.4),mg,c=c0); r=r+flare*t**1.05; r=r if last is None else np.maximum(r,last); last=r.copy()
        a=np.linspace(-lap[0],2*np.pi-lap[0]+lap[1],n) if lap else np.linspace(0,2*np.pi,n,endpoint=False); q=np.interp(a%(2*np.pi),thx,np.append(r,r[0]))
        if pleat: x=(a*pleat/(2*np.pi))%1.; tri=np.where(x<.72,x/.72,(1-x)/.28); q=q+amp*(tri-.5)*(.30+.70*t**.6)
        q=q+.10*t*np.sin(a*5+.7)*(flare>.4)+.05*t*np.sin(a*3+2)
        if lap: q=q+.13*np.linspace(1,0,n)   # 겉자락이 속자락 위로
        R.append(np.stack([c0[0]+np.sin(a)*q,y-sag*t*np.cos(a)*.5+(0 if not pleat else .015*np.cos(a*pleat)),c0[1]+np.cos(a)*q],1) if False else np.stack([c0[0]+np.sin(a)*q,np.full(n,y)-sag*t*np.maximum(0,-np.cos(a)),c0[1]+np.cos(a)*q],1))
    P_,u_,F_=tube(np.array(R),close=not lap,uvs=(.5,.5)); wt=w.skw(P_,min(y0,yb+.14),y1)
    if y0>yb+.5: b=np.clip((P_[:,1]-yb)/.8,0,1)[:,None]; wt=wt*(1-b)+nearW(P_)*b
    if hemband:
        k=int(rows*(1-hemband)); f0=[q for q in F_ if min(x for x,_ in q)//n<k]; f1=[q for q in F_ if min(x for x,_ in q)//n>=k]
        for nn,ff in((nm,f0),(nm.replace('_skirt','_band_skirt'),f1)): us=sorted({x for q in ff for x,_ in q}); ma={x:i for i,x in enumerate(us)}; w.piece(nn,(P_[us],u_,[[(ma[x],y) for x,y in q] for q in ff]),wt[us])
    else: w.piece(nm,(P_,u_,F_),wt)
cloth('peplum_skirt',yb+.16,hem-.75,.30,.42,0,0,(.42,.62),9)                                            # 남자 저고리 아랫자락
cloth('chima_skirt',bust+.05,ank+.22,.24,2.15,26,.30,None,30,.10,.12,n=208)                               # 치마: 가슴 아래에서 풍성하게
cloth('dopo_skirt',yb+.22,knee-1.9,.32,1.35,0,0,(.40,.75),24,.06,.10)                                    # 도포·두루마기 자락
cloth('kimono_skirt',yb+.22,ank+.30,.24,.30,0,0,(.55,.95),24,.05)                                         # 기모노: 곧게 떨어지고 앞이 겹침
cloth('hakama_skirt',yb+.30,ank+.25,.34,1.05,14,.30,None,24,None,n=168)                                   # 하카마·마면군: 넓은 맞주름
# --- 띠: 오비(넓은 띠 + 등 매듭), 술띠
def obi(nm,y,hh,mg,bow):
    rows_=[]; t_=w.trunk.th
    for dy,e in((-hh,-.06),(-hh*.96,.03),(-hh*.4,.06),(0,.07),(hh*.4,.06),(hh*.96,.03),(hh,-.06)): r_,c_=w.trunk.ring(y+dy,mg+e,h=.4); rows_.append(np.stack([c_[0]+np.sin(t_)*r_,np.full(len(t_),y+dy),c_[1]+np.cos(t_)*r_],1))
    g=[tube(np.array(rows_),uvs=(.5,.5))]; bz=rows_[3][:,2].min(); c_=np.array([0,y,bz-.16])
    if bow=='drum': g+=[rbox(c_+np.array([0,.18,-.12]),np.array([.78,.66,.26])),rbox(c_+np.array([0,.10,-.32]),np.array([.80,.13,.10]))]
    if bow=='knot': g+=[ell(c_,np.array([.20,.17,.14])),ell(c_+np.array([.42,.10,.02]),np.array([.36,.15,.08])),ell(c_+np.array([-.42,.06,.02]),np.array([.36,.15,.08]))]
    q=join(*g); w.piece(nm,q,nearW(q[0]))
obi('obi',yb+1.05 if F_ else yb+.35,.72 if F_ else .30,.40,'drum' if F_ else 'knot')
f_=w.at(-14,.42)[0]; f_[1]=yb+.32; ribbon('sash_skirt',f_+np.array([0,0,.10]),((.16,4.2),(-.18,3.6)),.15); obi('sulti',yb+.32,.13,.36,None)
# 노리개: 고름에 매단 술
if F_:
    c=kS_+np.array([.34,-.95,.18]); q=join(sweep([kS_+np.array([.14,-.1,.02]),kS_+np.array([.28,-.55,.12]),c],.018),ell(c+np.array([0,-.10,0]),np.array([.13,.16,.06])),*[sweep([c+np.array([dx*.3,-.25,0]),c+np.array([dx,-1.2,.03])],.035,n=5) for dx in(-.08,-.03,.03,.08)]); w.piece('norigae',q,nearW(np.tile(kS_,(len(q[0]),1))))
# ================= 활동복(깃 없음 · 감은 소매 · 네 폭 자락) =================
# 목선: 좁은 단 한 줄 + 사선 여밈선 + 매듭단추
def neckline(nm):
    a_=np.linspace(0,2*np.pi,44,endpoint=False); R=[]
    q=JP[JP[:,1]>ny-1.3]; H=Hull(np.stack([q[:,0],np.zeros(len(q)),q[:,2]],1),44) if False else None
    c=np.array([np.stack([np.sin(a_)*NR*1.10,np.full(44,ny-.10),nkc[2]+np.cos(a_)*NR*1.04],1)])[0]; c[:,1]-=.42*np.maximum(0,np.cos(a_))**1.2; c=out(c,.05); g=sweep(c,.085,.055,7,True); w.piece(nm,g,nearW(g[0]))
neckline('neck_edge')
e0=surf(NR*.62,ny-.62); p_=np.array([surf(NR*.62*(1-t)-NR*1.75*t,(ny-.62)*(1-t)+(yb+.45)*t+.18*np.sin(np.pi*t)) for t in np.linspace(0,1,18)]); g=band(p_,.10,.10,edge=.09); g1=band(out(p_+np.array([-.02,-.16,0]),.0),.022,.075,edge=.03); w.piece('wrap_line',join(g,g1),np.concatenate([nearW(g[0]),nearW(g1[0])]))
kb=[p_[int(i)]+np.array([0,0,.16]) for i in(2,6,10,14)]; g=join(*[join(ell(k_,np.array([.085,.085,.075])),sweep([k_+np.array([-.24,.06,-.05]),k_+np.array([.24,-.06,-.05])],.032,n=5)) for k_ in kb]); w.piece('knots',g,nearW(g[0]))
# 소매: 위팔은 넉넉하게 부풀다 팔꿈치 아래에서 조여 묶인다
sleeve('sl_bound',lambda t:(np.interp(t,[0,.18,.42,.56,.66,.84,1],[.58,.78,.84,.78,.52,.46,.43]),.42*np.exp(-((t-.50)/.13)**2)),.98,None,30)
def forearm(nm,turns,rx,rz,t0,t1,lift,cross=False,pad=.02):   # 팔뚝을 감는 띠
    g=[];wt=[]
    for sd,sg in(('l',1),('r',-1)):
        S_,E_,H_=arm_pts(sd); lo=nrm(H_-E_); L2=np.linalg.norm(H_-E_); D=nrm(np.array([0,-.3,-.95])-lo*(np.array([0,-.3,-.95])@lo)); X=nrm(np.cross(lo,D))
        for s_ in((1,-1) if cross else (1,)):
            pts=[]
            for u in np.linspace(0,1,int(turns*18)): a=u*turns*2*np.pi*s_; l=(t0+(t1-t0)*u)*L2; r=np.interp(t0+(t1-t0)*u,[0,.25,.6,1],[.60,.55,.49,.45])+lift; pts.append(E_+lo*l+X*np.cos(a)*r+D*np.sin(a)*r)
            q=sweep(pts,rx,rz,6); g.append(q); k=np.zeros((len(q[0]),W.shape[1])); k[:,JI['lowerarm_'+sd]]=1; wt.append(k)
    q=join(*g); w.piece(nm,q,np.concatenate(wt))
forearm('arm_wrap',7.5,.035,.095,.20,.97,.0); forearm('arm_cord',3.0,.022,.030,.22,.92,.075,True)
# 가죽 완갑: 바깥쪽을 덮는 판 + 끈 셋
g=[];wt=[]
for sd,sg in(('l',1),('r',-1)):
    S_,E_,H_=arm_pts(sd); lo=nrm(H_-E_); L2=np.linalg.norm(H_-E_); D=nrm(np.array([0,-.3,-.95])-lo*(np.array([0,-.3,-.95])@lo)); X=nrm(np.cross(lo,D))*sg; R=[]
    for u in np.linspace(.14,.96,12): r=np.interp(u,[0,.25,.6,1],[.66,.61,.54,.50])+.02*np.cos(u*30); a=np.linspace(-2.0,2.0,15); R.append(np.array([E_+lo*u*L2+(X*np.cos(x)+D*np.sin(x))*(r+(.0 if abs(x)<1.9 else -.06)) for x in a]))
    q=tube(np.array(R),close=False,uvs=(.5,.5)); G_=[q]
    for u in(.24,.55,.88): r=np.interp(u,[0,.25,.6,1],[.67,.62,.55,.51]); G_.append(sweep([E_+lo*u*L2+(X*np.cos(x)+D*np.sin(x))*r for x in np.linspace(0,2*np.pi,20,endpoint=False)],.03,.06,6,True))
    q=join(*G_); g.append(q); k=np.zeros((len(q[0]),W.shape[1])); k[:,JI['lowerarm_'+sd]]=1; wt.append(k)
w.piece('bracer',join(*g),np.concatenate(wt))
# 네 폭 자락: 앞 둘은 좁게 겹치고 옆·뒤가 트인다. 폭마다 두 겹 주름과 도톰한 단
def panels(nm,y1,flare,spec,mg=.40):
    H=Hull(w.trunk.P,108); y0=yb+.25; c0=H.c(yb+.2)[0]; thx=np.append(H.th,2*np.pi); g=[];wt=[];gb=[];wb=[]
    for ac,hw_,ln,ex in spec:
        rows,n=22,17; yy=y0+(y1-y0)*ln; R=[];last=None
        for i in range(rows):
            t=i/(rows-1); y=y0+(yy-y0)*t; r,_=H.ring(max(y,w.trunk.P[:,1].min()+.4),mg+ex,c=c0); r=r+flare*t**1.05; r=r if last is None else np.maximum(r,last); last=r
            a=ac+np.linspace(-hw_,hw_,n)*(1-.10*t); q=np.interp(a%(2*np.pi),thx,np.append(r,r[0])); q=q+.09*t*np.cos(np.linspace(-1,1,n)*np.pi*2.5)+.05*np.linspace(1,-1,n)
            R.append(np.stack([c0[0]+np.sin(a)*q,np.full(n,y)-.10*t*np.cos(np.linspace(-1,1,n)*1.5),c0[1]+np.cos(a)*q],1))
        R=np.array(R); q=tube(R,close=False,uvs=(.5,.5)); g.append(q); wt.append(w.skw(q[0],y0,y1))
        path=np.concatenate([R[2:,0],R[-1,1:-1],R[2:,-1][::-1]]); s=sweep(path,.028,.075,5); v_=np.repeat(np.concatenate([[(y0-p[1])*.5] for p in path]),5)   # 단: 자락과 똑같이 흔들리도록 v 를 맞춘다
        s=(s[0],np.array([[s[1][k][0],0] for k in range(len(s[1]))]),s[2]); 
        for f__ in s[2]:
            for x,y in f__: s[1][y][1]=(y0-s[0][x][1])*.5
        gb.append(s); wb.append(w.skw(s[0],y0,y1))
    w.piece(nm+'_skirt',join(*g),np.concatenate(wt)); w.piece(nm+'_edge_skirt',join(*gb),np.concatenate(wb))
panels('jarak',knee-2.0,1.05,[(.34,.40,1.,.10),(-.34,.40,.97,.04),(1.55,.62,.90,.0),(-1.55,.62,.90,.0),(np.pi-.36,.42,1.05,.05),(np.pi+.36,.42,1.02,.0)])
panels('jarak_s',knee+.55,.75,[(.36,.44,1.,.10),(-.36,.44,.96,.04),(1.55,.60,.86,.0),(-1.55,.60,.86,.0),(np.pi,.80,1.0,.02)])
# 등 뒤로 날리는 긴 띠
bz=w.at(180,.44)[0]; bz[1]=yb+.35; bz[2]-=.62; g=[];wt=[]
for dx,ln in((.35,5.6),(-.30,4.9)):
    R=[]
    for t in np.linspace(0,1,22): c=bz+np.array([dx*t*1.6,-ln*t,-1.25*t-.10*np.sin(t*6)*t]); tw=.35*np.sin(t*4+dx*4)*t; R.append(np.array([c+np.array([sx*.20*np.cos(tw),0,sx*.20*np.sin(tw)]) for sx in(-1,-.33,.33,1)]))
    q=tube(np.array(R),close=False,uvs=(.5,.5)); g.append(q); wt.append(nearW(np.tile(bz,(len(q[0]),1))))
q=join(ell(bz,np.array([.20,.17,.13])),ell(bz+np.array([.34,.06,0]),np.array([.28,.14,.08])),ell(bz+np.array([-.34,.04,0]),np.array([.28,.14,.08]))); w.piece('tail_knot',q,nearW(q[0])); w.piece('tail_skirt',join(*g),np.concatenate(wt))
obi('wide_belt',yb+.42,.42,.36,None)
# 어깨 덧판(일본 무인): 어깨에서 옆으로 뻗는 천 판
g=[];wt=[]
for sd,sg in(('l',1),('r',-1)):
    S_=arm_pts(sd)[0]; R=[]
    for u in np.linspace(0,1,9): x=sg*(NR*1.15+(abs(S_[0])+.85-NR*1.15)*u); y=np.interp(u,[0,.55,1],[ny+.02,S_[1]+.72,S_[1]+.50]); R.append(np.array([[x,y-.06*abs(z)**2-.10*u*z*z,S_[2]+z*(1.0-.25*u)*.95] for z in np.linspace(-1,1,9)]))
    q=tube(np.array(R),close=False,uvs=(.5,.5)); q2=(q[0]-np.array([0,.07,0]),q[1],[f[::-1] for f in q[2]]); s=sweep(np.concatenate([np.array(R)[:,0],np.array(R)[-1,1:-1],np.array(R)[:,-1][::-1]]),.045,n=6); q=join(q,q2,s); g.append(q); k=nearW(q[0]); k[:,armT_]*=.35; k/=k.sum(1,keepdims=True); wt.append(k)
w.piece('shoulder_wing',join(*g),np.concatenate(wt))

obi('chest_belt',bust+.12,.36,.40,None)   # 치마말기: 겹치마 윗단을 덮어 또렷하게

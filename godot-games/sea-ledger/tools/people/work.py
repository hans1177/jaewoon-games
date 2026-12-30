# human.py 안에서 실행: 나라마다 다른 일꾼 옷·모자·수염·신발 조각(단위 dm)
SW=lambda: None
# --- 모자
w.piece('hat_cone',join(lathe([(.02,1,1.50),(.06,1,1.53),(.14,1,1.49),(.72,1,.84),(1.30,.88,.26),(1.72,.54,.05),(1.94,.22,0),(1.98,.02,0)],lambda t,i:.010*np.cos(t*48)*(i<5)),lathe([(1.66,.40,0),(1.18,.80,.22),(.66,1,.78),(.02,1,1.48)])))   # 삿갓·농라·스게가사: 속이 빈 원뿔
w.piece('hat_pyrae',join(lathe([(.04,1,.92),(.08,1,.95),(.18,1,.86),(.32,1,.20),(.62,.98,.08),(1.02,.88,.02),(1.36,.64,0),(1.50,.30,0),(1.54,.02,0)],lambda t,i:.010*np.cos(t*40)*(i<4))))   # 패랭이
w.piece('hat_cap',join(lathe([(.16,1,.03),(.18,1,.075),(.42,1,.07),(.70,.97,.05),(.92,.86,.03),(1.05,.62,.01),(1.12,.34,0),(1.14,.02,0)],lambda t,i:.006*np.cos(t*22))))   # 납작한 둥근 모자(쿠피·타키야)
bz=headpt(np.array([2.2]),np.array([np.interp(2.2,th,r)*.55]),c,by+1.25,tl)[0]; bp=[bz+np.array([.95*t+.45*t*t,.42*np.sin(t*2.6)-1.35*t*t,-.25*t-.20*t*t]) for t in np.linspace(0,1,16)]
w.piece('hat_barret',join(lathe([(-.05,1,.07),(.10,1,.15),(.30,1,.15),(.42,1,.08)]),lathe([(.36,1,.06),(.70,1.02,.08),(1.02,.92,.08),(1.28,.70,.05),(1.44,.40,.02),(1.50,.02,0)],lambda t,i:.014*np.cos(t*9+i)),sweep(bp,.62,.46,14,taper=np.linspace(1,.16,16)),ell(np.array(bp[-1])+np.array([0,-.08,0]),np.array([.13]*3))))   # 바레티나: 옆으로 늘어진 붉은 털모자
w.piece('hat_hachi',join(*[sweep(headpt(th,r+.10+.02*k_,c,by+.04+k_*.15,tl)+np.stack([0*th,.03*np.sin(th*17+k_*2),0*th],1),.055,.06,7,True) for k_ in range(3)],ell(headpt(np.array([.55]),np.array([np.interp(.55,th,r)+.16]),c,by+.20,tl)[0],np.array([.17,.13,.12])),*[tube(np.array([[headpt(np.array([.55]),np.array([np.interp(.55,th,r)+.18]),c,by+.20,tl)[0]+np.array([dx*t+sx*.07,dy*t,.05*t]) for sx in(-1,0,1)] for t in np.linspace(0,1,5)]),close=False) for dx,dy in((.35,.30),(.40,-.20))]))   # 하치마키
def hood(mg,k,ph0=1.0): return [onhead(dirs(TH,line(TH)*q*ph0),mg*(.35 if i==0 else 1)+.010*np.sin(TH*k+i)*(i>0)) for i,q in enumerate(np.linspace(1.04,.03,16))]
hv=tube(hood(.17,9)); ed=sweep(onhead(dirs(TH,line(TH)*1.03),.13),.035,.05,6,True); w.piece('hat_coif',join(hv,ed))   # 아마 두건(코이프)
# 머릿수건: 머리를 덮고 뒤와 옆으로 어깨까지 흘러내린다
vt_=np.radians(np.linspace(62,298,46)); s0=onhead(dirs(vt_,np.interp(np.degrees(vt_),[62,95,180,265,298],np.radians([84,96,104,96,84]))),.20); yS=ny-.95; rs_,cs_=w.trunk.ring(yS,.30,h=.5); vr=[]
for t in np.linspace(0,1,15):
    a=vt_*(1-t*.10)+np.pi*t*.10; e=np.stack([cs_[0]+np.sin(a)*np.interp(a%(2*np.pi),w.trunk.th,rs_)*(1.0),np.full(len(a),yS-.55*np.maximum(0,-np.cos(a))),cs_[1]+np.cos(a)*np.interp(a%(2*np.pi),w.trunk.th,rs_)],1); q=s0*(1-t)+e*t; f_=np.sin(np.pi*min(1,t*1.15))
    q[:,0]+=np.sin(a)*(.10*f_+.05*t*np.sin(a*11)); q[:,2]+=np.cos(a)*(.10*f_+.05*t*np.sin(a*11)); vr.append(q)
kT=cKDTree(TP)
for i in range(6,len(vr)):   # 어깨를 파고들지 않게 옷 겉으로 민다
    d,ix=kT.query(vr[i],k=5); q=TP[ix].mean(1); n_=nrm(TN[ix].mean(1)); h=((vr[i]-q)*n_).sum(1); vr[i]+=n_*np.maximum(0,.14-h)[:,None]*(d.mean(1)<1.2)[:,None]
w.piece('hat_veil',join(tube(hood(.20,7)),tube(vr,close=False),sweep(onhead(dirs(TH,line(TH)*1.03),.16),.035,.05,6,True)))
# --- 수염: 온수염 조각을 잘라 나라마다 다른 모양으로
if not F_:
    bf=[p for p in m.parts if p['name']=='beard_full'][0]; bv=bf['p']/S+np.array([0,m.gy,0]); mu=np.mean([m.V[i] for k in JV if k in('joint-mouth',) for i in JV[k]],0) if 'joint-mouth' in JV else np.array([0,bv[:,1].max()*.45+bv[:,1].min()*.55,bv[:,2].max()]); y0_,y1_=bv[:,1].min(),bv[:,1].max(); ml=y0_+(y1_-y0_)*.60
    def bcut(nm,fn,mv=None):
        t_=bf['t'][fn(bv[bf['t']].mean(1))]; u_,inv=np.unique(t_,return_inverse=True); q={k:(v[u_] if isinstance(v,np.ndarray) and len(v)==len(bf['p']) and k!='t' else v) for k,v in bf.items()}; q['t']=inv.reshape(-1,3); q['name']=nm
        if mv is not None: q['p']=(mv(q['p']/S+np.array([0,m.gy,0]))-np.array([0,m.gy,0]))*S
        m.parts.append(q)
    bcut('beard_mous',lambda c:(c[:,1]>ml-.10)&(np.abs(c[:,0])<.42)&(c[:,2]>bv[:,2].max()-.55))
    bcut('beard_goat',lambda c:(np.abs(c[:,0])<.36)&(c[:,2]>bv[:,2].max()-.75))
    def longer(v):
        t=np.clip((ml-.25-v[:,1])/(ml-.25-y0_),0,1); v=v.copy(); v[:,1]-=1.15*t**1.4; v[:,0]*=1-.25*t; v[:,2]+=.10*t; return v
    bcut('beard_long',lambda c:c[:,1]<99,longer)
    def wisp(v):
        t=np.clip((ml-.25-v[:,1])/(ml-.25-y0_),0,1); v=v.copy(); v[:,1]-=.75*t**1.4; v[:,0]*=1-.45*t; return v
    bcut('beard_wisp',lambda c:(np.abs(c[:,0])<.34)&(c[:,2]>bv[:,2].max()-.75),wisp)   # 가늘고 성긴 동아시아 수염
if not F_:   # 수염 더: 콧수염+턱수염 · 턱선만 · 짧게 다듬은 · 얇은 콧수염 · 말아 올린 콧수염 · 세 가닥 긴 수염
    zf_=bv[:,2].max()
    mo_=lambda c:(c[:,1]>ml-.10)&(np.abs(c[:,0])<.42)&(c[:,2]>zf_-.55)
    bcut('beard_vandyke',lambda c:mo_(c)|((np.abs(c[:,0])<.30)&(c[:,2]>zf_-.70)&(c[:,1]<ml-.10)),lambda v:(lambda t:np.stack([v[:,0]*(1-.55*t),v[:,1]-.42*t**1.3,v[:,2]+.06*t],1))(np.clip((ml-.25-v[:,1])/(ml-.25-y0_),0,1)))
    bcut('beard_curtain',lambda c:(c[:,1]<ml-.42)|(np.abs(c[:,0])>.52))
    def trim(v):
        t=np.clip((ml-.15-v[:,1])/(ml-.15-y0_),0,1); v=v.copy(); v[:,1]+=.22*t**1.2; v[:,2]-=.07*t; v[:,0]*=1-.05*t; return v
    bcut('beard_short',lambda c:c[:,1]<99,trim)
    bcut('beard_thin',mo_,lambda v:np.stack([v[:,0]*.92,ml+.015+(v[:,1]-ml-.015)*.70,v[:,2]+.004],1))
    def lip(x): q=bv[(np.abs(np.abs(bv[:,0])-abs(x))<.10)&(np.abs(bv[:,1]-ml)<.14)]; return np.array([x,ml+.03,(q[:,2].max() if len(q) else zf_-.2)+.015])
    chin=bv[(np.abs(bv[:,0])<.12)&(bv[:,1]<ml-.35)]; ch0=np.array([0,ml-.52,chin[np.abs(chin[:,1]-(ml-.52))<.2][:,2].max()-.02])
    def strand(P_,r0,n=26): P_=np.array(P_); t=np.linspace(0,1,n); u=np.linspace(0,1,len(P_)); q=np.stack([np.interp(t,u,P_[:,i]) for i in range(3)],1); q[1:-1]=(q[:-2]+2*q[1:-1]+q[2:])/4; q[1:-1]=(q[:-2]+2*q[1:-1]+q[2:])/4; return sweep(q,r0,r0*.8,7,taper=np.linspace(1,.12,n)**.8)
    g=[];h=[]
    for sg in(-1,1):
        for k in range(5):   # 가닥 다섯을 조금씩 벌려 결이 보이게
            o=np.array([0,(k-2)*.028,-.012*abs(k-2)]); a_,b_,c_=[lip(sg*x)+o for x in(.03,.20,.36)]
            g.append(strand([a_,b_,c_+np.array([sg*.02,-.03,.02]),c_+np.array([sg*.15,-.01,.03]),c_+np.array([sg*.24,.10,.03]),c_+np.array([sg*.25,.21,.02]),c_+np.array([sg*.18,.27,.01])],.052))
            h.append(strand([a_,b_,c_,c_+np.array([sg*.05,-.22,-.03]),c_+np.array([sg*.05,-.62,-.04]),c_+np.array([sg*(.01+.02*k),-1.10-.05*k,.0])],.040))
    for k in range(11): x=(k-5)*.030; h.append(strand([ch0+np.array([x,.04,-.03*abs(k-5)/5]),ch0+np.array([x*1.1,-.35,.05]),ch0+np.array([x*.9,-.95,.04]),ch0+np.array([x*.3,-1.35-.09*(5-abs(k-5))+.12*((k*7)%3-1),.0])],.036))
    hw_=lambda q:(lambda z:(z.__setitem__((slice(None),JI['head']),1),z)[1])(np.zeros((len(q[0]),W.shape[1]))); q=join(*g); w.piece('beard_curl',q,hw_(q)); q=join(*h); w.piece('beard_sage',q,hw_(q))
# --- 앞치마: 허리끈 + 앞자락 + (가죽 앞치마용) 가슴판
def apron(nm,y1,wdth,mg,bib,fl=.42):
    H=Hull(w.trunk.P,108); g=[]; aa=np.radians(np.linspace(-wdth,wdth,26)); c0=H.c(yb)[0]; last=None; R=[]
    for i,y in enumerate(np.linspace(yb+.12,y1,14)):
        t=i/13; r0,_=H.ring(max(y,w.trunk.P[:,1].min()+.4),mg,c=c0); r0=r0+fl*t**1.1; r0=r0 if last is None else np.maximum(r0,last); last=r0; rr=np.interp(aa%(2*np.pi),np.append(H.th,2*np.pi),np.append(r0,r0[0]))+.035*np.cos(aa*13)*t; R.append(np.stack([c0[0]+np.sin(aa)*rr,np.full(len(aa),y)-.10*t*np.cos(aa*2),c0[1]+np.cos(aa)*rr],1))
    A=tube(R,close=False,uvs=(.5,.5)); WT=w.skw(A[0],yb+.12,y1); G=[A]; WW=[WT]
    r_,c_=w.trunk.ring(yb+.08,mg+.03,h=.4); t_=w.trunk.th; st=sweep(np.stack([c_[0]+np.sin(t_)*r_,np.full(len(t_),yb+.08),c_[1]+np.cos(t_)*r_],1),.035,.075,6,True); G.append(st); WW.append(w.body_w(st[0]))
    if bib:
        ys=np.linspace(yb+.10,ny-1.55,9); B=[]
        for i,y in enumerate(ys): hw=.98-.30*i/8; B.append([front(x,y)+np.array([0,0,mg*.75]) for x in np.linspace(-hw,hw,13)])
        q=tube(B,close=False,uvs=(.5,.5)); G.append(q); WW.append(w.body_w(q[0]))
        for sg in(-1,1):
            p0=front(sg*.62,ny-1.6)+np.array([0,0,mg*.8]); p1=np.array([sg*nx*1.05,ny-.12,nh[:,2].mean()]); kS=cKDTree(TP); pts=[]
            for t in np.linspace(0,1,14):
                q0=p0*(1-t)+p1*t; d_,ix_=kS.query(q0,k=8); c_=TP[ix_].mean(0); n_=nrm(TN[ix_].mean(0)); pts.append(q0+n_*max(0,.09-(q0-c_)@n_) if t>.12 else q0)
            q=sweep(pts,.05,.03,6); G.append(q); WW.append(w.body_w(q[0]))
    w.piece(nm,join(*G),np.concatenate(WW))
apron('apron',knee+.15,54,.30,False,1.25); apron('apron_long',knee-1.5,64,.42,True)
# --- 긴 치마(유럽·항구 여자 일옷), 허리에 두르는 천(룽기·사롱), 긴 겉저고리 밑단
ank=m.V[list(JV['joint-l-ankle'])].mean(0)[1]
w.skirt('gown_skirt',yb+.14,ank+.55,.17,1.55,0,15,.13,rows=22); w.skirt('lungi_skirt',yb+.10,ank+1.35,.12,.55,0,7,.06,rows=18); w.skirt('tunic_skirt',yb+.12,knee+1.15,.13,.70,0,13,.09,rows=12)
# --- 어깨 두르개: 어깨와 가슴 위만 덮는 천 + 앞 매듭
P,u,F=w.vest(.46,ny-2.75,sleeve=.80,neck=.15,vneck=1.5); w.piece('shawl',(P,u,F)); w.piece('shawl_trim',w.rim(P,.045))
# --- 정강이 감개(각반)
g=[]
for sg in(-1,1):
    for i,y in enumerate(np.linspace(ank+.35,knee-.75,15)): L_=loop(m.V[BVI],sg,y,.10+.02*(i%2),tilt=.10); g.append(sweep(L_,.050,.155,6,True))
w.piece('leg_wrap',join(*g))
# --- 맨발(정강이까지) + 끈신·짚신·나막신
FB=[q for q in BODYF if m.V[[a for a,_ in q]][:,1].max()<ank+2.6 and abs(W[[a for a,_ in q]][:,hnd].sum())<.05]; b_=np.repeat(np.arange(NV)[:,None],3,1); w_=np.tile([1.,0,0],(NV,1)); m.add('feet',m.V,BT,FB,b_,w_,nv=vnormals(m.V,tris([[a for a,_ in q] for q in BODYF])))
fv=m.V[BVI][m.V[BVI][:,1]<ank+.15]; so=[];st=[];cl=[];gb=[];gs=[]
for sg in(-1,1):
    q=fv[np.sign(fv[:,0])==sg]; z0,z1=q[:,2].min(),q[:,2].max(); gy_=q[:,1].min(); zz=np.linspace(z0-.06,z1+.08,16); mid=[];hw=[]
    for z in zz: k=q[np.abs(q[:,2]-z)<.22]; k=k if len(k)>3 else q[np.argsort(np.abs(q[:,2]-z))[:8]]; lo=k[k[:,1]<gy_+.45] if (k[:,1]<gy_+.45).sum()>3 else k; mid.append((lo[:,0].min()+lo[:,0].max())/2); hw.append((lo[:,0].max()-lo[:,0].min())/2)
    mid,hw=sm(np.r_[mid,mid[::-1]],1)[:16],sm(np.r_[hw,hw[::-1]],1)[:16]; en=np.sqrt(np.clip(1-np.abs(np.linspace(-1,1,16))**6,0.06,1)); out=np.concatenate([np.stack([mid+hw*1.12*en,zz],1),np.stack([mid-hw*1.12*en,zz],1)[::-1]]); so.append(tube([np.stack([out[:,0]*k_+(1-k_)*mid.mean(),np.full(32,y),out[:,1]*k_+(1-k_)*zz.mean()],1) for k_,y in((.02,gy_-.16),(.96,gy_-.16),(1.0,gy_-.12),(1.0,gy_-.02),(.97,gy_+.02),(.02,gy_+.02))]))
    top_=lambda x,z:(lambda k:k[:,1].max() if len(k) else gy_+.4)(q[(np.abs(q[:,0]-x)<.18)&(np.abs(q[:,2]-z)<.22)])
    def over(z,mgr=.05,wd=.10): i=int(np.argmin(abs(zz-z))); xs=np.linspace(-1,1,13); pts=np.array([[mid[i]+x*hw[i]*1.06,max(gy_+.02,top_(mid[i]+x*hw[i]*.9,z)+mgr) if abs(x)<.95 else gy_+.02,z] for x in xs]); pts[:,1]=np.convolve(np.pad(pts[:,1],1,'edge'),[.25,.5,.25],'valid'); return sweep(pts,wd,.035,6)
    st+= [over(z1-.62),over(z1-1.02)]; an=loop(m.V[BVI],sg,ank+.12,.05,tilt=.25); st.append(sweep(an,.03,.075,6,True)); th_=np.array([mid[-4],top_(mid[-4],z1-.45)+.05,z1-.42])
    # 게다: 네모난 나무판 + 굽 두 개 + 발가락 사이로 꿰어 양옆으로 갈라지는 끈(하나오)
    zc_=(z0+z1)/2; hl=(z1-z0)/2+.12; hb=hw.max()*1.10; a4=np.linspace(0,2*np.pi,36,endpoint=False); sq_=np.stack([np.sign(np.sin(a4))*np.abs(np.sin(a4))**.42*hb+mid.mean(),np.sign(np.cos(a4))*np.abs(np.cos(a4))**.42*hl+zc_],1)
    gb.append(tube([np.stack([sq_[:,0]*k_+(1-k_)*mid.mean(),np.full(36,y),sq_[:,1]*k_+(1-k_)*zc_],1) for k_,y in((.02,gy_-.22),(.95,gy_-.22),(1.,gy_-.18),(1.,gy_-.05),(.96,gy_-.01),(.02,gy_-.01))]))
    for zt in(zc_-hl*.42,zc_+hl*.40): gb.append(rbox(np.array([mid.mean(),gy_-.44,zt]),np.array([hb*.97,.24,.12])))
    pk=np.array([np.interp(z1-.62,zz,mid)-sg*hw.max()*.28,gy_+.02,z1-.52]); pt_=pk+np.array([0,max(.30,top_(pk[0],pk[2])-gy_+.10),-.02]); gs.append(sweep(np.array([pk,pt_]),.045,.045,8))
    for s_ in(-1,1):
        e_=np.array([np.interp(zc_+.05,zz,mid)+s_*hw.max()*1.02,gy_+.0,zc_-.12]); P4=[]
        for t in np.linspace(0,1,14): p_=pt_*(1-t)+e_*t; p_[0]+=s_*.22*np.sin(np.pi*t); y_=top_(p_[0],p_[2])+.07; p_[1]=max(p_[1],y_ if t<.86 else gy_+.05); P4.append(p_)
        P4=np.array(P4); P4[1:-1,1]=np.convolve(P4[:,1],[.25,.5,.25],'valid'); gs.append(sweep(P4,.095,.070,8))
    # 나막신: 통나무를 파낸 둥근 신
    R=[]
    for i,z in enumerate(np.linspace(z0-.16,z1+.26,22)):
        t=i/21; x=np.interp(z,zz,mid); h_=np.interp(z,zz,hw)*1.30*np.sqrt(max(.02,1-abs(2*t-1)**5)); hg=np.interp(t,[0,.12,.45,.58,.80,.94,1],[.55,.86,.62,.98,.92,.62,.10]); lift=np.interp(t,[0,.75,1],[0,0,.34]); aa=np.linspace(0,2*np.pi,22,endpoint=False); R.append(np.stack([x+np.sin(aa)*h_,gy_-.20+lift+np.where(np.cos(aa)>0,.30+np.cos(aa)*(hg-.10),.30+np.cos(aa)*.30),np.full(22,z)],1))
    cl.append(tube(R))
w.piece('sandal_sole',join(*so)); w.piece('sandal_strap',join(*st)); w.piece('clogs',join(*cl)); w.piece('geta_wood',join(*gb)); w.piece('geta_strap',join(*gs))
for n_ in('sandal_sole','sandal_strap','clogs','geta_wood','geta_strap'):   # 신발은 발과 함께 움직인다
    p=[x for x in m.parts if x['name']==n_][0]; ft=[x for x in m.parts if x['name']=='feet'][0]; k_=cKDTree(ft['p']); d,ix=k_.query(p['p'],k=5); q=1/(d+.01)**2; q/=q.sum(1,keepdims=True); p['W']=(ft['W'][ix]*q[:,:,None]).sum(1)
# --- 헐렁한 저고리(동아시아·남아시아 윗옷): 몸 굴곡이 드러나지 않게 가슴에서 곧게 떨어지고 소매 통이 넓다
dc_=[p for p in m.parts if p['name']=='doublet'][0]['clo']; JV_=TP.copy(); JF=[q for q in dc_.f] ; nb=[set() for _ in range(len(JV_))]
for q in JF:
    a_=[x for x,_ in q]
    for i in range(len(a_)): nb[a_[i]].add(a_[(i+1)%len(a_)]); nb[a_[(i+1)%len(a_)]].add(a_[i])
wA=(W[dc_.b]*np.maximum(dc_.w,0)[:,:,None]).sum(1); ar=np.clip(wA[:,[JI[x] for x in JI if 'upperarm' in x or 'lowerarm' in x or 'hand' in x]].sum(1)*1.2,0,1); lo_=np.clip(wA[:,arm].sum(1),0,1)
ygr=np.linspace(ny-1.0,hem-.2,40); rr_=[]; cc_=w.trunk.c(yb)[0]; last=None
for y in ygr: q,_=w.trunk.ring(y,.16,c=cc_); q=q if last is None else np.maximum(q,last*.992); last=q; rr_.append(q)
rr_=np.array(rr_); thx=np.append(w.trunk.th,2*np.pi)
P=JV_+TN*(.20+.10*ar+.24*lo_)[:,None]
for i in range(len(P)):
    p=P[i]; 
    if ar[i]>.55 or p[1]>ny-1.0: continue
    d=np.array([p[0]-cc_[0],p[2]-cc_[1]]); a=np.arctan2(d[0],d[1])%(2*np.pi); R0=np.linalg.norm(d); k=np.argmin(abs(ygr-p[1])); Rh=np.interp(a,thx,np.append(rr_[k],rr_[k][0])); u=np.clip((p[1]-(yb+.15))/1.0,0,1)*np.clip((ny-1.0-p[1])/.5,0,1)*(1-ar[i]/.55); R1=max(R0,R0*(1-u)+Rh*u); P[i,[0,2]]=cc_+d/max(R0,1e-6)*R1
fix=np.array([len(x)<3 for x in nb]); edge=np.zeros(len(P),bool); from collections import Counter
ec_=Counter(tuple(sorted((q[i][0],q[(i+1)%len(q)][0]))) for q in JF for i in range(len(q)))
for (a,b),n_ in ec_.items():
    if n_==1: edge[a]=edge[b]=True
NBL=[np.array(sorted(x)) if x else np.array([i]) for i,x in enumerate(nb)]
for _ in range(9): P=np.where((edge|fix)[:,None],P,P*.4+.6*np.array([P[x].mean(0) for x in NBL]))
for _ in range(2): P=np.array([P[x].mean(0) if edge[i] and False else P[i] for i,x in enumerate(NBL)])
# 천 주름: 소매는 돌려 가며, 몸판은 세로로
nn_=vnormals(P,tris([[a for a,_ in q] for q in JF])); f_=.035*np.sin(P[:,1]*5.2+P[:,0]*2.2)*ar+.030*np.sin(np.arctan2(P[:,0]-cc_[0],P[:,2]-cc_[1])*15)*(1-ar)*np.clip((ny-1.2-P[:,1])/1.5,0,1); P=P+nn_*f_[:,None]
m.add('loose_top',P,dc_.vt,JF,dc_.b,np.where(np.abs(dc_.w).sum(1,keepdims=True)>0,dc_.w,0)); kL=cKDTree(P); nL=vnormals(P,tris([[a for a,_ in q] for q in JF]))
for nm in('git','goreum'):   # 깃과 고름을 새 저고리 겉으로 옮긴 짝
    o_=[p for p in m.parts if p['name']==nm][0]; v=o_['p']/S+np.array([0,m.gy,0]); q={k:(x.copy() if isinstance(x,np.ndarray) else x) for k,x in o_.items()}; d,ix=cKDTree(JV_).query(v,k=6); h0=((v-JV_[ix].mean(1))*nrm(TN[ix].mean(1))).sum(1)
    if nm=='goreum': sh=nrm(nL[kL.query(v.mean(0),k=20)[1]].mean(0)); c0=v[np.argmax(v[:,1])]; d,ix=kL.query(c0,k=8); up_=max(0,.12-(c0-P[ix].mean(0))@sh); v=v+sh*up_+np.array([0,0,.04])
    else:
        d,ix=kL.query(v,k=6); n_=nrm(nL[ix].mean(1)); h=((v-P[ix].mean(1))*n_).sum(1); v=v+n_*(np.maximum(h0,.03)-h)[:,None]
    q['p']=(v-np.array([0,m.gy,0]))*S; q['name']=nm+'_l'; m.parts.append(q)

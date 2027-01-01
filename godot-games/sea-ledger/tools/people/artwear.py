# human.py 안에서 실행: GPT 원화(앞·뒤 한 장씩)를 재서 옷을 재단하고 그림의 천을 그대로 입힌다(단위 dm, 그림은 px).
# 치수는 ref/east/marks.json(어깨·팔꿈치·허리·단 자리)과 그림 윤곽에서 잰다. 조각 이름 = <앞글자>_top, _sleeve_skirt, _belt, _low_skirt, _ties_skirt, _knot
from PIL import Image as _I, ImageFilter as _IF
_RD=os.path.join(os.path.dirname(os.path.abspath(__file__)),'ref/east/'); _MK=json.load(open(_RD+'marks.json')); _X0,_AW=192,640
def _mask(a):   # 회색 바탕을 뺀 윤곽
    b=np.median(np.concatenate([a[:20,:40].reshape(-1,3),a[:20,-40:].reshape(-1,3)]),0); return np.abs(a.astype(float)-b).max(2)>14
def _halfw(M,cx,y):   # 가운데에서 이어진 옷 폭의 반
    r=M[int(np.clip(y,0,1023))]; i=cx
    if not r[cx]:   # 트임 한가운데면 바깥에서 찾는다
        q=np.where(r[cx-60:cx+60])[0]; 
        if len(q)==0: return None
        i=cx-60+q[np.argmin(np.abs(q-60))]
    a=i
    while a>0 and r[a-1:a].any() : a-=1
    b=i
    while b<1022 and r[b+1]: b+=1
    return max(cx-a,b-cx)
def artwear(key):
    K=_MK[key]; pf=K['prefix']; A=[np.array(_I.open(_RD+key+s).convert('RGB').resize((1024,1024))) for s in('_front.png','_back.png')]; M=[_mask(a) for a in A]; cx=512
    s=(K['sole']-K['crown'])/(hy+.12-m.gy); Yof=lambda py: m.gy+(K['sole']-py)/s   # 그림 높이 → 몸 높이
    b0,b1=K['belt']; ybm=(b0+b1)/2; yB=yb+.30; yN=ny-.50
    def Y(py):   # 목·허리·바닥을 몸에 맞춘다
        return np.interp(-py,[-K['sole'],-ybm,-K['neck']],[m.gy,yB,yN]) if np.isscalar(py) else np.interp(-np.asarray(py,float),[-K['sole'],-ybm,-K['neck']],[m.gy,yB,yN])
    def PY(y): 
        y=np.asarray(y,float); q=np.interp(y,[m.gy,yB,yN],[K['sole'],ybm,K['neck']]); return np.where(y>yN,K['neck']-(y-yN)*s,q)
    UV=lambda px,py,bk: np.stack([(np.clip(px-_X0,2,_AW-3)+(_AW if bk else 0))/(2*_AW),1-np.clip(py,2,1021)/1024],-1)
    # 앞 그림에서 끈을 지운 천(옆 천으로 메운다)
    from scipy import ndimage as nd
    def solid(a,mk): ix=nd.distance_transform_edt(~nd.binary_erosion(mk,iterations=3),return_distances=False,return_indices=True); return a[ix[0],ix[1]]
    A0=[a.copy() for a in A]; A=[solid(a,k_) for a,k_ in zip(A,M)]
    F=A[0].copy().astype(float)
    for (x0,x1),t in zip(K['tie_col'],K['ties']):
        y1=int(t[3][1])+14; w_=x1-x0; sd=-1 if (x0+x1)/2<cx else 1; src=F[b1-2:y1,x0-w_:x0][:,::-1] if sd<0 else F[b1-2:y1,x1:x1+w_][:,::-1]
        blk=F[b1-2:y1,x0:x1]; r_=np.linspace(0,1,w_); fe=np.clip(np.minimum(r_,1-r_)*8,0,1)[None,:,None]; F[b1-2:y1,x0:x1]=blk*(1-fe)+src*fe
    atlas=np.concatenate([F[:,_X0:_X0+_AW],A[1][:,_X0:_X0+_AW]],1)
    ties=np.concatenate([A[0][:,_X0:_X0+_AW],A[1][:,_X0:_X0+_AW]],1)
    lum=nd.gaussian_filter(atlas.mean(2),2.2); big=nd.gaussian_filter(lum,26); hgt=np.clip((lum-big)/60,-1,1); gx=nd.sobel(hgt,1)*1.1; gy_=nd.sobel(hgt,0)*1.1; nrm_=np.stack([-gx,gy_,np.ones_like(gx)*1.6],-1); nrm_/=np.linalg.norm(nrm_,axis=2,keepdims=True)
    TD=OUT+'/tex/'; os.makedirs(TD,exist_ok=True); _I.fromarray(np.clip(atlas,0,255).astype(np.uint8)).save(TD+f'art_{key}.webp',quality=90); _I.fromarray(((nrm_*.5+.5)*255).astype(np.uint8)).save(TD+f'art_{key}_n.webp',quality=88)
    _I.fromarray(ties.astype(np.uint8)[:640,:_AW]).save(TD+f'art_{key}_tie.webp',quality=90)
    col=lambda x,y: [round(float(v)/255,3) for v in A[0][y-4:y+4,x-4:x+4].reshape(-1,3).mean(0)]
    def put(nm,P,U,F_,wt,hang=None):
        q=w.piece(nm,(P,U,F_),wt); v=q['p']/S+np.array([0,m.gy,0]); q['uv2']=np.stack([np.zeros(len(v)),np.maximum(0,((hang if hang is not None else 0)-v[:,1]))*.5 if hang is not None else np.zeros(len(v))],1); return q
    # 1) 윗옷: 몸판에 앞·뒤 그림을 바로 비춘다
    jl=[p for p in m.parts if p['name']=='jeo_long'][0]; F0=[q for q in dc_.f if armW[[a for a,_ in q]].mean()<.62]; P=np.array(JP); k_=nrm(JN)
    sx=K['torso_hw']/2.28 if not F_ else K['torso_hw']/2.13; pyv=PY(P[:,1]); uf=UV(cx+P[:,0]*sx,pyv,0); ub=UV(cx-P[:,0]*sx,pyv,1); n0=len(P); FF=[[(a,a if k_[[x for x,_ in q]][:,2].mean()>-.05 else a+n0) for a,_ in q] for q in F0]
    m.add(pf+'_top',JP,np.concatenate([uf,ub]),FF,dc_.b,np.where(np.abs(dc_.w).sum(1,keepdims=True)>0,dc_.w,0)); m.parts[-1]['uv2']=np.zeros((len(m.parts[-1]['p']),2))
    # 2) 소매: 팔꿈치까지 넉넉하고 띠 아래는 팔에 감긴다. 그림의 팔 축을 따라 천을 붙인다
    a_=np.array(K['arm'],float); l1=np.linalg.norm(a_[1]-a_[0]); l2=np.linalg.norm(a_[2]-a_[1]); hwt=np.array(K['arm_hw'],float); G=[];WT=[]
    for sd,sg in(('l',1),('r',-1)):
        S_,E_,H_=arm_pts(sd); a1=np.linalg.norm(E_-S_); a2=np.linalg.norm(H_-E_); L_=a1+a2; up=nrm(E_-S_); lo=nrm(H_-E_); s0=S_-up*.55+np.array([-sg*.15,.02,0]); rows,n=40,26; R=[];wt=[];U=[]
        for i in range(rows):
            t=i/(rows-1); l=t*L_*.985; k=1/(1+np.exp(-(l-a1)*3.0)); c=(S_+up*l)*(1-k)+(E_+lo*(l-a1))*k; ax=nrm(up*(1-k)+lo*k)
            if t<.10: c=c*(t/.10)+s0*(1-t/.10)
            Zv=np.array([0,0,1.]); Zv=nrm(Zv-ax*(Zv@ax)); X=nrm(np.cross(ax,Zv)); hwp=np.interp(t,hwt[:,0],hwt[:,1]); r=hwp/s*.97*np.interp(t,[0,.08,.20,1],[.66,.84,1,1]); b=K['band']
            if t>b: r=max(r,np.interp((l-a1)/a2,[0,.25,.6,1],[.60,.55,.49,.44])+.05)+.030*np.sin(l*14.0)   # 감은 띠의 겹
            ph=np.linspace(0,2*np.pi,n,endpoint=False); drop=.16*np.sin(np.pi*np.clip((t-.12)/(b-.12),0,1)) if t<b else 0   # 팔꿈치 위로 천이 처진다
            sag=np.array([0,-1.,0])-ax*(np.array([0,-1.,0])@ax); q=c+X*(np.cos(ph)*r)[:,None]+Zv*(np.sin(ph)*r*.94)[:,None]+sag*(drop*(1+np.cos(ph-np.arctan2(sag@Zv,sag@X)))*.5)[:,None]; R.append(q)
            pt=(1-k)*(a_[0]+(a_[1]-a_[0])*min(1.15,l/a1))+k*(a_[1]+(a_[2]-a_[1])*max(-.15,(l-a1)/a2)); da=nrm(np.append((1-k)*(a_[1]-a_[0])+k*(a_[2]-a_[1]),0))[:2]; pn=np.array([-da[1],da[0]]); pn=pn if pn[0]<0 else -pn   # 그림에서 팔 바깥쪽(왼쪽 화면 팔)
            outw=np.sign((X*np.array([sg,.6,0])).sum()) or 1; o=(.2*np.cos(ph)+.8*(1-2*np.where(ph<=np.pi,ph,2*np.pi-ph)/np.pi))*outw; uv=[]
            for bk in(0,1):
                px=pt[0]+pn[0]*o*hwp*.90; py=pt[1]+pn[1]*o*hwp*.90
                px=np.append(px,px[0]); py=np.append(py,py[0]); uv.append(UV(px,py,bk))   # 그림 왼쪽 팔을 양팔에 쓴다(왼팔은 거울)
            U.append(uv); z=np.zeros((n,W.shape[1])); z[:,JI['lowerarm_'+sd]]=k; z[:,JI['upperarm_'+sd]]=1-k; bb=np.clip(1-t/.16,0,1); wt.append(z*(1-bb)+nearW(q)*bb)
        P_,_,Fq=tube(np.array(R)); UU=np.concatenate([np.array([u[0] for u in U]).reshape(-1,2),np.array([u[1] for u in U]).reshape(-1,2)]); nu=rows*(n+1); FQ=[]
        for q in Fq:
            j=min(x%n for x,_ in q) if not {x%n for x,_ in q}>={0,n-1} else n-1; zc=np.sin((j+.5)/n*2*np.pi); FQ.append([(x,y+(0 if zc>=0 else nu)) for x,y in q])
        G.append((P_,UU,FQ)); WT.append(np.concatenate(wt))
    g=join(*G); put(pf+'_sleeve_skirt',*g,np.concatenate(WT)); m.parts[-1]['uv2'][:]=0
    # 3) 허리띠
    def ringuv(nm,y0,y1,py0,py1,fn,rows,wt,hang,sf=None,sb=None,pleat=0.):   # 앞반·뒷반을 따로 만든 고리. fn(y,py) → (반폭, 앞뒤 반두께, z 가운데)
        g=[];ws=[]
        for bk in(0,1):
            for hf in((0,) if (sb if bk else sf) is None else (1,-1)):
                R=[];U=[];n=30 if hf==0 else 18
                for i in range(rows):
                    t=i/(rows-1); py=py0+(py1-py0)*t; y=y0+(y1-y0)*t; hx,hz,zc=fn(y,py,t); hp=hwpx(py,bk)
                    lo_=0. if hf==0 else np.arcsin(np.clip(np.interp(py,*np.array(sb if bk else sf,float).T)/hp,0,.95)); a=np.linspace(-np.pi/2,np.pi/2,n) if hf==0 else np.linspace(lo_,np.pi/2,n)*hf
                    if hf<0: a=a[::-1]
                    a=a*(1.0 if hf else 1.0); w_=1+pleat*t*np.cos(a*13+bk)*np.cos(a)**.5 if pleat else 1.; x=np.sin(a)*hx*w_; z=np.cos(a)*hz*w_*(1 if not bk else -1)+zc; R.append(np.stack([x if not bk else -x,np.full(n,y),z],1)); U.append(UV(cx+(.2*np.sin(a)+.8*a/(np.pi/2))*hp*.975,np.full(n,py),bk))
                R=np.array(R); r_,n_,_=R.shape; Fq=[[(i*n_+j,)*2,((i+1)*n_+j,)*2,((i+1)*n_+j+1,)*2,(i*n_+j+1,)*2] for i in range(r_-1) for j in range(n_-1)]; P_=R.reshape(-1,3); g.append((P_,np.array(U).reshape(-1,2),Fq)); ws.append(wt(P_))
        q=join(*g); return put(nm,*q,np.concatenate(ws),hang)
    HW={bk:{} for bk in(0,1)}
    for bk in(0,1):
        ys=np.arange(K['belt'][0],int(K['low'][-1][1])+1); hw=np.array([_halfw(M[bk],cx,y) or np.nan for y in ys],float); ok=~np.isnan(hw); hw=np.interp(ys,ys[ok],hw[ok]); HW[bk]=(ys,nd.gaussian_filter1d(nd.median_filter(hw,9),3))
    hwpx=lambda py,bk: float(np.interp(py,*HW[bk]))
    _w0=[p for p in m.parts if p['name']=='wide'][0]; _wd=_w0['p']/S+np.array([0,m.gy,0]); H_=Hull(w.trunk.P,108); fl=w.trunk.P[:,1].min()+.4; last={}
    def body_r(y,mg):   # 그 높이에서 몸이 차지하는 반폭·반두께
        r_,c_=H_.ring(max(y,fl),mg); X_=np.sin(H_.th)*r_+c_[0]; Z_=np.cos(H_.th)*r_+c_[1]; q=_wd[np.abs(_wd[:,1]-y)<.3]; X_=np.r_[X_,q[:,0]*.94] if len(q) else X_; Z_=np.r_[Z_,q[:,2].max()*.94+.10,q[:,2].min()*.94-.10] if len(q) else Z_; return np.abs(X_).max(),(Z_.max()-Z_.min())/2,(Z_.max()+Z_.min())/2
    yb0,yb1=Y(b0),Y(b1)
    def fbelt(y,py,t): hx,hz,zc=body_r(yB,.20); e=.05*np.sin(np.pi*min(1,max(0,t)))+(-.10 if t in(0,1) else 0); return max(hx,hwpx(ybm,0)/s*.98)+e,hz+.06+e,zc
    ringuv(pf+'_belt',yb0+.04,yb1-.04,b0+2,b1-2,fbelt,9,lambda P_:nearW(P_),None)
    # 4) 아랫자락: 층마다. 윤곽 폭을 그대로 쓰고 앞뒤 두께는 몸보다 넉넉하게
    P0,U0=[],[]; parts0=len(m.parts); zz=body_r(yB,.2)[2]
    for ti,(p0,p1) in enumerate(K['low']):
        y0,y1=Y(p0),Y(p1); nx=len(K['low'])-1-ti; mg=.10+.10*nx; sl=(K['slits'][ti] if 'slits' in K else 1); shr=K['shrink'][ti] if 'shrink' in K else 1.
        def flow(y,py,t,mg=mg):
            hx,hz,zc=body_r(max(y,knee),mg); wx=max((hwpx(py,0)+hwpx(py,1))/2/s*(shr if py<K['low'][0][1] else 1),hx+(0 if shr<1 else .05)); dz=max(hz,wx*.74); return wx,dz,zc*(1-t*.5)+zz*t*.5
        yt0,yb_=Y(K['low'][0][0]),Y(K['low'][-1][1])
        q=ringuv(pf+'_low%s_skirt'%('' if ti==0 else ti+1),y0,y1,p0,p1,flow,26,lambda P_:w.skw(P_,yt0,yb_-.6),yt0,K.get('slit_f') if sl else None,K.get('slit_b') if sl else None,.014)
    # 5) 앞으로 늘어진 허리끈 두 가닥과 매듭(그림 조각을 그대로 오려 붙인 얇은 천)
    g=[];ws=[]; TU=lambda px,py: np.stack([(px-_X0)/_AW,1-py/640],-1); zf=lambda y: max(fbelt(yB,ybm,.5)[1]+zz,0)
    for t_ in K['ties']:
        pts=np.array(t_[:4],float); hw_=t_[4]; R=[];U=[]
        for i in range(24):
            t=i/23; py=pts[0,1]+(pts[3,1]-pts[0,1])*t; px=np.interp(py,pts[:,1],pts[:,0]); y=float(Y(py)); hx,dz,zc=flow(y,py,0) if False else (hwpx(py,0)/s,max(body_r(max(y,knee),.3)[1],hwpx(py,0)/s*.76),zz); x=(px-cx)/s; z=zc+dz*np.sqrt(max(.1,1-(x/hx)**2))+.12+.04*t; e=np.array([-1,-.92,0,.92,1.]); R.append(np.stack([x+e*hw_/s,np.full(5,y),z+np.array([-.05,0,.03,0,-.05])],1)); U.append(TU(px+e*hw_*.96,np.full(5,py)))
        R=np.array(R); Fq=[[(i*5+j,)*2,((i+1)*5+j,)*2,((i+1)*5+j+1,)*2,(i*5+j+1,)*2] for i in range(23) for j in range(4)]; P_=R.reshape(-1,3); g.append((P_,np.array(U).reshape(-1,2),Fq)); ws.append(nearW(np.tile(np.array([0,yB,zz+1.]),(len(P_),1))))
    if not g: return {'pants':None}
    q=join(*g); put(pf+'_ties_skirt',*q,np.concatenate(ws),float(Y(K['ties'][0][0][1])))
    kx,ky,kw,kh=K['knot']; c=np.array([(kx-cx)/s,float(Y(ky)),fbelt(yB,ybm,.5)[1]+zz+.10]); e=ell(np.zeros(3),np.array([kw/s,kh/s,.20]),16,10); P_=e[0]+c; put(pf+'_knot',P_,TU(kx+e[0][:,0]*s*.95,ky-e[0][:,1]*s*.95),[[(a,a) for a,_ in q] for q in e[2]],nearW(P_))
    return {'neck':col(512,K['neck']-6),'top':col(560,280),'low':col(int(cx-hwpx(p1-60,0)*.5),int(K['low'][-1][1])-60),'belt':col(470,int(ybm)),'band':col(int(a_[1][0]*.45+a_[2][0]*.55),int(a_[1][1]*.45+a_[2][1]*.55)),'pants':None}
_C={}
for _k in _MK:
    if _k.endswith('_'+sex) and os.path.exists(_RD+_k+'_front.png'): _C[_k]=artwear(_k); print('ART',_k,_C[_k])
# 무릎 아래에서 오므려 묶은 통바지
wd_=[p for p in m.parts if p['name']=='wide'][0]
def balloon(ytie):
    q={k:(np.array(v) if isinstance(v,np.ndarray) else v) for k,v in wd_.items()}; v=q['p']/S+np.array([0,m.gy,0]); sg=np.where(v[:,0]>0,1.,-1.); lx=np.array([np.median(v[(sg==s_)&(np.abs(v[:,1]-ytie)<.5)][:,[0,2]],0) for s_ in(1,-1)]); C=np.where(sg[:,None]>0,lx[0],lx[1]); t=np.clip((ytie+1.5-v[:,1])/1.5,0,1); k=.74+.40*np.clip(t/.55,0,1)*np.clip((1.05-t)/.4,0,1)-.22*np.clip((t-.78)/.22,0,1)**1.6
    v[:,[0,2]]=C+(v[:,[0,2]]-C)*k[:,None]; q['p']=(v-np.array([0,m.gy,0]))*S; q['t']=q['t'][v[q['t']][:,:,1].max(1)>ytie-.02]; q['name']='balloon'; m.parts.append(q)
balloon(m.gy+2.85)

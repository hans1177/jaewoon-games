# 사람 없이: 원화 폴더 → 설정 파일. python3 auto.py <이름> <표시 이름> <원화 접두어>
# <접두어>_body.png(전신 정면·옆·뒤), <접두어>_head.png(얼굴 정면·옆·뒤), <접두어>_prop.png(무기 정면·옆·뒤, 없어도 됨)
import sys,json,os,numpy as np,cv2
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sheets
from scipy.ndimage import gaussian_filter1d
def classes(a):
    h=cv2.cvtColor(a.astype(np.uint8),cv2.COLOR_RGB2HSV).astype(float);H,S,V=h[...,0]*2,h[...,1]/255,h[...,2]/255
    linen=(H>14)&(H<62)&(S>.045)&(S<.34)&(V>.66)   # 흰·베이지 천: 밝고 따뜻한 빛이라 푸르스름한 쇠와 갈린다
    return {'gold':(H>28)&(H<54)&(S>.50)&(V>.35),'steel':(S<.24)&(V>.25)&~linen,'linen':linen,'blue':(H>200)&(H<275)&(S>=.24)&(V>.10),'skin':(H>10)&(H<34)&(S>.34)&(S<.72)&(V>.68),'leather':(H<32)&(S>.28)&(V>.12)&(V<.56)}
def run(id,name,pre):
    im=cv2.cvtColor(cv2.imread(pre+'_body.png'),cv2.COLOR_BGR2RGB);F,_=sheets.split(im);x0,y0,x1,y1,m=F[0];HH=y1-y0;ft=np.where(m[y1-int(.05*HH):y1].any(0))[0];cx=(ft[0]+ft[-1])/2;C=classes(im);C={k:v&m for k,v in C.items()}
    def part(t0,t1,a,b,fig=None):   # 몸 높이 비율과 가운데에서의 거리로 네모를 잡아 재질 비율을 잰다(양쪽 평균)
        r=slice(y0+int(t0*HH),y0+int(t1*HH));xs=[c for s in (1,-1) for c in range(int(cx+s*a*HH),int(cx+s*b*HH),s)];n=max(1,m[r][:,xs].sum());return {k:float(v[r][:,xs].sum()/n) for k,v in C.items()}
    top=lambda d:max(d,key=d.get)
    P={};log={}
    chest=part(.27,.33,.045,.085);steel=chest['steel']>max(chest['blue'],chest['linen']);P['cuirass']={'steel':True} if steel else {}
    if not steel: P['tabard_front']={}
    w=max(np.ptp(np.where(m[y0+int(t*HH)])[0]) for t in np.linspace(.20,.26,7))/HH;sh=part(.20,.25,.10,.15)
    if sh['steel']+sh['gold']>.35: P['pauldron']={'size':round(float(np.clip(.72+(w-.306)*1.97,.62,1.2)),2),**({'single':True} if part(.255,.285,.135,.175)['gold']<.12 else {})}
    em=C['gold'][y0+int(.20*HH):y0+int(.33*HH),int(cx-.075*HH):int(cx+.075*HH)];n,l,st,ce=cv2.connectedComponentsWithStats(em.astype(np.uint8))
    mid=[i for i in range(1,n) if abs(ce[i][0]-.075*HH)<.02*HH and st[i,4]>.0004*HH*HH and st[i,2]<.14*HH]
    if mid: i=max(mid,key=lambda i:st[i,4]);P['emblem']={'z':round(float(1.80*(1-.20-ce[i][1]/HH)),3),'size':round(float(np.clip(st[i,2]/HH/.125,.45,1.05)),2)}
    col=part(.160,.185,.015,.045);P['collar']={} if col['steel']>col['blue'] else {'mat':'blue','rim':.0065}
    # 자락: 가운데에서 바깥까지 칸마다 '천 바로 아래 금테'가 있는지 본다. 대부분 칸에 있으면 둘러 입은 자락, 가운데만이면 앞자락
    hit=[];tot=0
    for dx in np.arange(.025,.105,.004):
        for s_ in (1,-1):
            x=int(cx+s_*dx*HH);tot+=1;c=C['gold'][y0+int(.50*HH):y0+int(.76*HH),x];b=(C['blue']|C['linen'])[y0+int(.50*HH)-9:y0+int(.76*HH)-9,x];rr=[k for k in np.where(c)[0] if b[max(0,k-4):k+4].mean()>.7]
            if rr: hit.append(.50+rr[0]/HH)
    cov=len(hit)/tot;log['자락 금테']=round(cov,2);lw=np.array([C['leather'][y,int(cx-.06*HH):int(cx+.06*HH)].mean() for y in range(y0+int(.33*HH),y0+int(.50*HH))]);wide=(lw>.35).mean()*.17>.062   # 띠가 여러 개면 금단이 가려져 덜 잡힌다
    ts=part(.47,.54,.065,.10);plate=ts['steel']+ts['gold']>.35 and ts['steel']>ts['blue'];log['허벅지 판']=round(ts['steel'],2)   # 엉덩이 옆이 쇠판이면 둘러 입은 치마가 아니라 앞자락+허벅지 판(무릎 금테를 치마 끝으로 잘못 세지 않게)
    if cov>(.33 if wide else .62) and not plate: P['skirt']={'end':round(float(1.80*(1-np.median(hit))),3)}
    else: P['tabard']={}
    ts=part(.47,.54,.065,.10)
    if 'skirt' not in P and ts['steel']+ts['gold']>.35: P['tasset']={}
    # 팔뚝: 몸통 바깥의 덩어리를 따라간다
    A={k:0. for k in C}
    for t in np.linspace(.375,.445,12):
        r=y0+int(t*HH);xs=np.where(m[r])[0];br=np.where(np.diff(xs)>3)[0]
        if len(br)>=2:
            for q in (xs[:br[0]+1],xs[br[-1]+1:]):
                for k_ in C: A[k_]+=C[k_][r,q].mean()/24
    log['팔뚝']={k_:round(v,2) for k_,v in A.items()};b=max(('steel','leather','blue','linen'),key=lambda k_:A[k_])
    if b=='steel': P['vambrace']={}
    elif b=='leather': P['vambrace']={'mat':'leather'}
    elif A['gold']>.10: P['cuff']={}
    lg=part(.78,.88,.03,.10)
    if lg['steel']+lg['gold']>.4:
        r=y0+int(.80*HH);xs=np.where(m[r])[0];br=np.where(np.diff(xs)>3)[0];lw=(br[0]+1)/HH if len(br) else .09;P['greave']={'size':round(float(np.clip(.84+(lw-.081)*3.1,.72,1.05)),2)}
    if 'greave' not in P: P['boots']={'top':round(float(1.80*(1-next((t for t in np.linspace(.70,.90,41) if part(t,t+.01,.02,.09)['leather']>.55),.745))),3)}   # 정강이받이가 없으면 긴 부츠: 가죽색이 시작되는 높이
    bx0,by0,bx1,by1,bm=F[2];bc=(bx0+bx1)/2;r=slice(by0+int(.45*HH),by0+int(.80*HH));q=bm[r][:,int(bc-.10*HH):int(bc+.10*HH)]   # 뒤 그림에서 다리 사이가 안 보이면 망토
    if q.mean()>.97 and 'skirt' not in P: P['cape']={'end':.2}
    P['hair']={'locks':'auto'};arms='cutlass';fam='blade'
    if os.path.exists(pre+'_prop.png'):
        pi=cv2.cvtColor(cv2.imread(pre+'_prop.png'),cv2.COLOR_BGR2RGB);G,_=sheets.split(pi,3,26,True);a0,b0,a1,b1,pm=G[0];ra=(b1-b0)/(a1-a0);wd=np.array([pm[y].sum() for y in range(b0,b1)],float);head=np.argmax(gaussian_filter1d(wd,3))/len(wd);log['무기 길쭉함']=round(ra,1)
        slim=(b1-b0)/max(np.median(wd),1);log['자루 가늘기']=round(float(slim),1)   # 머리 장식이 넓어도 자루가 길고 가늘면 지팡이·창이다
        if ra>7 or slim>22: fam,arms='pole','spear';W={'length':2.05,'grip':.52,'res':900,'round_from':.25}
        elif head<.35 and wd[int(.7*len(wd))]<wd.max()*.3: fam,arms='heavy','warhammer';W={'length':1.05,'grip':.72,'round_from':.0,'bevel':.4}
        else: fam,arms='blade','cutlass';W={'length':1.02,'grip':.80}
        P['weapon']={'kind':'art','art':pre+'_prop.png',**W}
    # ── 원화 파일이 있으면 스스로 켜는 부품 ──
    CA={};pt={};ex=lambda *q:next((pre+x for x in q if os.path.exists(pre+x)),None)
    bw,qv,ar,br_,sd=ex('_bow.png'),ex('_quiver_3view.png','_quiver.png'),ex('_arrow.png'),ex('_hair_braid.png'),ex('_shield.png')
    if bw: P['bow']={'art':bw,'length':1.02,'arrow_length':.66};P.pop('weapon',None);fam,arms='bow','english_longbow'
    if qv: P['quiver']={'art':qv,'length':.40,**({'arrow':ar,'arrow_length':.52} if ar else {})}
    if br_: P['braid']={'art':br_}
    if sd: P['shield']={'art':sd,'height':.84};fam,arms='shield','mace';log['방패 원화']=sd
    # 깃 테두리: 목 바깥쪽 깃 꼭대기의 색. 금빛이 아니면 그 색 그대로
    hs=cv2.cvtColor(im,cv2.COLOR_RGB2HSV).astype(float);smp=[]
    nk=y0+int(.09*HH)+int(np.argmin([m[y].sum() for y in range(y0+int(.09*HH),y0+int(.19*HH))]));hw=m[nk].sum()/2
    for s_ in (1,-1):
        for dx in np.linspace(1.06,1.36,10):
            x=int(cx+s_*hw*dx);q=np.where(m[nk:nk+int(.05*HH),x])[0]
            if len(q)>12 and q[0]>0: smp+=[im[nk+q[0]+k_,x] for k_ in (3,4)]
    if len(smp)>6:
        sq=np.array(smp,float);t=np.median(sq[sq.sum(1)>=np.percentile(sq.sum(1),60)],0);   # 그늘진 점은 빼고
        hh=cv2.cvtColor(np.uint8([[t]]),cv2.COLOR_RGB2HSV)[0,0].astype(float);log['깃 테두리']=[int(x) for x in t]+['채도 %.2f'%(hh[1]/255)]
        if hh[1]/255<.38 and hh[2]>120 and 8<hh[0]*2<60: CA['rim_mat']={'collar':'trim'};pt['trim']=[int(min(255,x*1.08)) for x in t]
    # 팔 보호대 테두리: 금이 거의 없으면 가죽 단으로
    if P.get('vambrace',{}).get('mat')=='leather':
        e9=[];
        for t in np.linspace(.36,.46,40):
            r=y0+int(t*HH);xs=np.where(m[r])[0];b9=np.where(np.diff(xs)>3)[0]
            if len(b9)>=2: e9.append(np.mean([C['gold'][r,q].mean() for q in (xs[:b9[0]+1],xs[b9[-1]+1:])]))
        log['보호대 금테']=round(float(np.max(np.convolve(e9,np.ones(3)/3,'valid'))) if len(e9)>4 else 0,2)
        if log['보호대 금테']<.45: P['vambrace']['rim']=.6;CA.setdefault('rim_mat',{})['vambrace']='leather2'
    # 허리 가죽이 넓거나 띠가 둘 이상이면 입체 허리띠 대신 원화에 그려진 그대로
    lw=np.array([C['leather'][y,int(cx-.06*HH):int(cx+.06*HH)].mean() for y in range(y0+int(.33*HH),y0+int(.50*HH))]);log['허리 가죽 높이']=round(float((lw>.35).mean()*.17),3)
    if (lw>.35).mean()*.17>.062: CA['belt']=False
    fr=round(float(np.clip(1.0+(w-.306)*.85,.94,1.18)),3);hv=float(np.clip((w-.306)/.142,0,1))
    # 여자: 어깨 폭에 견준 목 굵기와 입술 붉기로 짐작한다. 틀리면 설정의 sex 로 고친다
    hi=cv2.cvtColor(cv2.imread(pre+'_head.png'),cv2.COLOR_BGR2RGB);Q,_=sheets.split(hi);e,xl,xr,_h=sheets.eyes(hi,Q[0][4]);d=(xr-xl)/2;mx9=int((xl+xr)/2);reg=hi[int(e+d*1.25):int(e+d*2.3),int(mx9-d*.5):int(mx9+d*.5)];la=cv2.cvtColor(reg,cv2.COLOR_RGB2LAB).astype(float)[...,1];lip=float(np.percentile(la,92)-np.median(la));fm=Q[0][4];nw=min(np.ptp(np.where(fm[y])[0]) for y in range(int(e+d*2.9),min(int(e+d*4.2),fm.shape[0]-2)) if fm[y].any())/d;female=lip>6.3 and nw<3.25;log['입술 붉기']=round(lip,1);log['목 굵기']=round(nw,2);log['여자']=bool(female)
    # 눈동자 색
    hi=cv2.cvtColor(cv2.imread(pre+'_head.png'),cv2.COLOR_BGR2RGB);Q,_=sheets.split(hi);e,xl,xr,_h=sheets.eyes(hi,Q[0][4]);d=(xr-xl)/2;s=np.concatenate([hi[int(e-d*.13):int(e+d*.16),int(x-d*.15):int(x+d*.15)].reshape(-1,3) for x in (xl,xr)]).astype(float);L=s.mean(1);sat=s.max(1)-s.min(1);s=s[(L>38)&(L<150)&(sat>28)];iris=(np.median(s,0)*1.12).clip(0,255).astype(int).tolist() if len(s)>20 else [92,60,36]
    R=dict(id=id,name=name,art={'body':pre+'_body.png','face_sheet':pre+'_head.png','front_box':[int(x0-8),int(y0-8),int(x1+8),int(y1+8)]},frame=fr,body={'strong':.15 if female else round(.45+.55*hv,2),'heavy':round(.35*hv,2)},sleeve=round(.35+.65*hv,2),landmarks='auto',parts=P,arms=arms,motion={'family':fam,'strength':1.0},palette={'iris':iris,**pt},**({'cast':CA} if CA else {}),**({'sex':'f'} if female else {}))
    print('차림새 읽기:',json.dumps(log,ensure_ascii=False));return R
if __name__=='__main__':
    R=run(*sys.argv[1:4]);p=os.path.join(os.path.dirname(os.path.abspath(__file__)),'recipes',sys.argv[1]+'.json');json.dump(R,open(p,'w'),ensure_ascii=False,indent=1);print(json.dumps({k:R[k] for k in('frame','body','parts','motion','palette')},ensure_ascii=False))

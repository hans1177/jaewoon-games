# 사람 없이: 원화 폴더 → 설정 파일. python3 auto.py <이름> <표시 이름> <원화 접두어>
# <접두어>_body.png(전신 정면·옆·뒤), <접두어>_head.png(얼굴 정면·옆·뒤), <접두어>_prop.png(무기 정면·옆·뒤, 없어도 됨)
import sys,json,os,numpy as np,cv2
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sheets
from scipy.ndimage import gaussian_filter1d
def classes(a):
    h=cv2.cvtColor(a.astype(np.uint8),cv2.COLOR_RGB2HSV).astype(float);H,S,V=h[...,0]*2,h[...,1]/255,h[...,2]/255
    return {'gold':(H>28)&(H<54)&(S>.50)&(V>.35),'steel':(S<.24)&(V>.25),'blue':(H>200)&(H<275)&(S>=.24)&(V>.10),'skin':(H>10)&(H<34)&(S>.34)&(S<.72)&(V>.68),'leather':(H<32)&(S>.28)&(V>.12)&(V<.56)}
def run(id,name,pre):
    im=cv2.cvtColor(cv2.imread(pre+'_body.png'),cv2.COLOR_BGR2RGB);F,_=sheets.split(im);x0,y0,x1,y1,m=F[0];HH=y1-y0;ft=np.where(m[y1-int(.05*HH):y1].any(0))[0];cx=(ft[0]+ft[-1])/2;C=classes(im);C={k:v&m for k,v in C.items()}
    def part(t0,t1,a,b,fig=None):   # 몸 높이 비율과 가운데에서의 거리로 네모를 잡아 재질 비율을 잰다(양쪽 평균)
        r=slice(y0+int(t0*HH),y0+int(t1*HH));xs=[c for s in (1,-1) for c in range(int(cx+s*a*HH),int(cx+s*b*HH),s)];n=max(1,m[r][:,xs].sum());return {k:float(v[r][:,xs].sum()/n) for k,v in C.items()}
    top=lambda d:max(d,key=d.get)
    P={};log={}
    chest=part(.27,.33,.045,.085);steel=chest['steel']>chest['blue'];P['cuirass']={'steel':True} if steel else {}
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
            x=int(cx+s_*dx*HH);tot+=1;c=C['gold'][y0+int(.50*HH):y0+int(.70*HH),x];b=C['blue'][y0+int(.50*HH)-9:y0+int(.70*HH)-9,x];rr=[k for k in np.where(c)[0] if b[max(0,k-4):k+4].mean()>.7]
            if rr: hit.append(.50+rr[0]/HH)
    cov=len(hit)/tot;log['자락 금테']=round(cov,2)
    if cov>.62: P['skirt']={'end':round(float(1.80*(1-np.median(hit))),3)}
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
    log['팔뚝']={k_:round(v,2) for k_,v in A.items()};b=max(('steel','leather','blue'),key=lambda k_:A[k_])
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
        if ra>7: fam,arms='pole','spear';W={'length':2.05,'grip':.52,'res':900,'round_from':.25}
        elif head<.35 and wd[int(.7*len(wd))]<wd.max()*.3: fam,arms='heavy','warhammer';W={'length':1.05,'grip':.72,'round_from':.0,'bevel':.4}
        else: fam,arms='blade','cutlass';W={'length':1.02,'grip':.80}
        P['weapon']={'kind':'art','art':pre+'_prop.png',**W}
    fr=round(float(np.clip(1.0+(w-.306)*.85,.94,1.18)),3);hv=float(np.clip((w-.306)/.142,0,1))
    # 눈동자 색
    hi=cv2.cvtColor(cv2.imread(pre+'_head.png'),cv2.COLOR_BGR2RGB);Q,_=sheets.split(hi);e,xl,xr,_h=sheets.eyes(hi,Q[0][4]);d=(xr-xl)/2;s=np.concatenate([hi[int(e-d*.13):int(e+d*.16),int(x-d*.15):int(x+d*.15)].reshape(-1,3) for x in (xl,xr)]).astype(float);L=s.mean(1);sat=s.max(1)-s.min(1);s=s[(L>38)&(L<150)&(sat>28)];iris=(np.median(s,0)*1.12).clip(0,255).astype(int).tolist() if len(s)>20 else [92,60,36]
    R=dict(id=id,name=name,art={'body':pre+'_body.png','face_sheet':pre+'_head.png','front_box':[int(x0-8),int(y0-8),int(x1+8),int(y1+8)]},frame=fr,body={'strong':round(.45+.55*hv,2),'heavy':round(.35*hv,2)},sleeve=round(.35+.65*hv,2),landmarks='auto',parts=P,arms=arms,motion={'family':fam,'strength':1.0},palette={'iris':iris})
    print('차림새 읽기:',json.dumps(log,ensure_ascii=False));return R
if __name__=='__main__':
    R=run(*sys.argv[1:4]);p=os.path.join(os.path.dirname(os.path.abspath(__file__)),'recipes',sys.argv[1]+'.json');json.dump(R,open(p,'w'),ensure_ascii=False,indent=1);print(json.dumps({k:R[k] for k in('frame','body','parts','motion','palette')},ensure_ascii=False))

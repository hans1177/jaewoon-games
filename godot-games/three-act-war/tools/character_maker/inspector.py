# 검사관: 원화와 3D를 같은 자리·같은 배율로 놓고 사람이 보듯 문제를 찾아 표시한다
# 쓰는 법: python3 inspector.py <이름>  → inspect_<이름>.jpg(문제에 네모), sl/taw/<이름>/defects.json
import json,subprocess,sys,cv2,numpy as np,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import sheets
from scipy.ndimage import distance_transform_edt as edt
k=sys.argv[1];D='sl/taw/%s/'%k;v=json.load(open(D+'view.json'));im=cv2.imread(v['body']);info=json.load(open(D+'info.json'));PAL=info['pal']
FG,_=sheets.split(cv2.cvtColor(im,cv2.COLOR_BGR2RGB));H,W=im.shape[:2]
def plug(m):
    m=m.copy();n,l,s,_=cv2.connectedComponentsWithStats((~m).astype(np.uint8),connectivity=4)
    for i in range(1,n):
        if s[i,4]<m.sum()*.03: m[l==i]=True
    return m
AM=[plug(q[4]) for q in FG];PART=[('머리·깃',115,190),('어깨·가슴',250,300),('허리·치마',450,300),('무릎·정강이',790,290)];VIEW=[('앞',0,v['cf'],0),('옆',-90,v['cs'],1),('뒤',180,v['cb'],2)]
def sidearm():   # 옆 그림의 팔이 정면 그림과 같은 벌린 자세인지, 똑바로 내린 자세인지 손끝 높이로 가린다
    lab=cv2.cvtColor(im,cv2.COLOR_BGR2LAB).astype(float);sk_=cv2.cvtColor(np.uint8([[PAL['skin']]]),cv2.COLOR_RGB2LAB)[0,0].astype(float);hit=(np.hypot(lab[...,1]-sk_[1],lab[...,2]-sk_[2])<16)&(np.abs(lab[...,0]-sk_[0])<70);R=[]
    for i in(0,1):
        x0,t,x1,b_=FG[i][:4];h_=b_-t;m=AM[i]&hit;m[:t+int(.36*h_)]=0;m[t+int(.72*h_):]=0;m=cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_OPEN,np.ones((5,5)));n,l,st,_=cv2.connectedComponentsWithStats(m)
        if n<2: return None
        j=1+int(np.argmax(st[1:,4]))
        if st[j,4]<.0006*h_*h_: return None
        R.append((st[j,1]+st[j,3]-t)/h_)
    return R[1]-R[0]
sa=sidearm();OPEN=sa is not None and sa<.018;print('옆 그림 팔: %s (손끝 차이 %s)'%('정면과 같은 벌린 자세' if OPEN else '내린 자세','없음' if sa is None else '%.3f'%sa))
A=','.join('idle:0.2:art:%d:%d:%d'%(y,c,h) for _,c,h in PART for _,y,_,_ in VIEW);subprocess.run(['bash','go.sh',A,'zz_%s.jpg'%k,'3'],env={**os.environ,'CHAR':k,'KEY':'1',**({'SIDEARM':'open'} if OPEN else {})},capture_output=True)
CL={'금':(205,150,62),'강철':(138,131,146),'천':PAL.get('under',(50,45,90)),'가죽':PAL['leather'],'살':PAL['skin'],'어둠':(38,26,24)};
hv_=cv2.cvtColor(im,cv2.COLOR_BGR2HSV).astype(float);ln_=AM[0]&(hv_[...,0]*2>14)&(hv_[...,0]*2<62)&(hv_[...,1]/255>.045)&(hv_[...,1]/255<.30)&(hv_[...,2]/255>.66)
if ln_.sum()>.05*AM[0].sum(): CL['흰천']=tuple(float(x) for x in np.median(cv2.cvtColor(im,cv2.COLOR_BGR2RGB)[ln_],0));print('흰 천 차림')   # 흰·베이지 옷을 살로 잘못 보지 않게
names=list(CL);C=cv2.cvtColor(np.uint8([list(CL.values())]),cv2.COLOR_RGB2LAB)[0].astype(float)
def classes(b,m):
    l=cv2.cvtColor(cv2.bilateralFilter(b,7,30,5),cv2.COLOR_BGR2LAB).astype(float);d=np.stack([np.sqrt(((l[...,0]-c[0])*.28)**2+(l[...,1]-c[1])**2+(l[...,2]-c[2])**2) for c in C],-1);o=d.argmin(-1);o[~m]=-1;return o
def rough(m):   # 윤곽이 얼마나 들쭉날쭉한지
    c,_=cv2.findContours(m.astype(np.uint8),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE);R=[]
    for q in c:
        if len(q)<200: continue
        p=q[:,0].astype(float);K=21;w=np.ones(K)/K;s=np.stack([np.convolve(np.pad(p[:,i],K//2,'wrap'),w,'valid') for i in(0,1)],1);e=np.linalg.norm(p-s,axis=1);inn=(p[:,0]>6)&(p[:,0]<473)&(p[:,1]>6)&(p[:,1]<633);R.append(np.c_[p,e][inn])
    return np.concatenate(R) if R else np.zeros((0,3))
MISS=[];OUTD=[];rows=[];wd_=AM[0].sum(1);ys0=np.where(wd_>0)[0][0];nk=ys0+int(np.argmin(wd_[ys0+int(.09*(np.where(wd_>0)[0][-1]-ys0)):ys0+int(.19*(np.where(wd_>0)[0][-1]-ys0))]))+int(.09*(np.where(wd_>0)[0][-1]-ys0));CHIN=nk   # 목에서 가장 가는 줄
for pn,c,h in PART:
    row=[]
    for vn,y,cx,fi in VIEW:
        M=np.float32([[640/h,0,240-cx*640/h],[0,640/h,320-c*640/h]]);a=cv2.warpAffine(im,M,(480,640),flags=cv2.INTER_CUBIC,borderValue=(140,140,140));ma=cv2.warpAffine(AM[fi].astype(np.uint8)*255,M,(480,640))>127;b=cv2.imread('out/%s/s_idle_0.2_art_%d_%d_%d.png'%(k,y,c,h));g=b.astype(int);mb=~((g[...,1]>g[...,0]+70)&(g[...,1]>g[...,2]+70));F=[]
        if vn=='옆':   # 팔은 자세가 달라 옆모습에서는 몸 앞뒤 끝만 본다
            arm=np.zeros_like(ma)
        # 1 구멍
        n,l,s,_=cv2.connectedComponentsWithStats((~mb).astype(np.uint8),connectivity=4)
        for i in range(1,n):
            x,y_,w,hh,A_=s[i]
            if A_>14 and x>0 and y_>0 and x+w<480 and y_+hh<640 and (ma[l==i].mean()>.5): F.append(('구멍',A_*6,(x,y_,w,hh)))
        # 2 튀는 색 조각: 원화 그 둘레에 없는 재질
        la=cv2.cvtColor(a,cv2.COLOR_BGR2LAB).astype(float);lb=cv2.cvtColor(b,cv2.COLOR_BGR2LAB).astype(float);bo=ma&mb;blr=lambda x,m:cv2.GaussianBlur(np.where(m,x,0).astype(np.float32),(0,0),38)/(cv2.GaussianBlur(m.astype(np.float32),(0,0),38)+1e-3);lb[...,0]=np.clip(lb[...,0]*np.clip(blr(la[...,0],bo)/np.maximum(blr(lb[...,0],bo),5),.6,1.8),0,255);b2=cv2.cvtColor(lb.astype(np.uint8),cv2.COLOR_LAB2BGR);ca,cb=classes(a,ma),classes(b2,mb)   # 밝기는 둘레끼리 맞춰 놓고 색만 본다
        ho=np.zeros_like(ma)
        if vn=='옆' and pn in ('어깨·가슴','허리·치마'): sk_=((ca==names.index('살'))|(cb==names.index('살'))).astype(np.uint8);sk_[:int(320+(430-c)*640/h)]=0;ho=cv2.dilate(cv2.morphologyEx(sk_,cv2.MORPH_OPEN,np.ones((7,7))),np.ones((31,31)))>0   # 손은 손가락 자세가 달라 겹치지 않는다: 손 둘레는 세지 않는다
        for t,nm in enumerate(names):
            same=[t]+([names.index('어둠')] if nm=='가죽' else [names.index('가죽'),names.index('천')] if nm=='어둠' else []);near=cv2.dilate(np.isin(ca,same).astype(np.uint8),np.ones((31,31)))>0;q=cv2.morphologyEx(((cb==t)&~near).astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)));n,l,s,_=cv2.connectedComponentsWithStats(q)
            for i in range(1,n):
                x,y_,w,hh,A_=s[i]
                if A_>70 and min(w,hh)>4 and ma[l==i].mean()>.6 and ho[l==i].mean()<.5: F.append(('튀는 조각('+nm+')',A_,(x,y_,w,hh)))
        # 2-2 빠진 조각: 원화에는 있는데 모델 그 둘레 어디에도 없는 재질(파묻히거나 지워진 리본·장식). 점수와 따로 적고, 늘어나면 합격시키지 않는다
        for t,nm in enumerate(names):
            if nm in('어둠','가죽'): continue
            near=cv2.dilate((cb==t).astype(np.uint8),np.ones((41,41)))>0;q=cv2.morphologyEx(((ca==t)&~near).astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)));n,l,s,_=cv2.connectedComponentsWithStats(q)
            for i in range(1,n):
                x,y_,w,hh,A_=s[i]
                if A_>140 and min(w,hh)>7 and mb[l==i].mean()>.6 and ho[l==i].mean()<.5: MISS.append(dict(부위=pn,방향=vn,재질=nm,크기=int(A_),자리=[int(cx+(x+w/2-240)*h/640),int(c+(y_+hh/2-320)*h/640)]))
        # 3 들쭉날쭉한 윤곽
        ra,rb=rough(ma),rough(mb);th=max(np.percentile(ra[:,2],97) if len(ra) else 2,2.2)*1.35
        if len(rb):
            z=np.zeros((640,480),np.uint8);bad=rb[rb[:,2]>th];z[bad[:,1].astype(int),bad[:,0].astype(int)]=1;z=cv2.dilate(z,np.ones((15,15)));n,l,s,_=cv2.connectedComponentsWithStats(z)
            for i in range(1,n):
                x,y_,w,hh,A_=s[i];cnt=(l[bad[:,1].astype(int),bad[:,0].astype(int)]==i).sum()
                if cnt>8: F.append(('거친 가장자리',int(cnt*14),(x,y_,w,hh)))
        # 4 윤곽 차이
        if vn!='옆':
            for nm,q in (('원화보다 좁음',ma&~mb),('원화보다 넓음',mb&~ma)):
                q=cv2.morphologyEx(q.astype(np.uint8),cv2.MORPH_OPEN,np.ones((9,9)));n,l,s,_=cv2.connectedComponentsWithStats(q)
                for i in range(1,n):
                    x,y_,w,hh,A_=s[i]
                    if A_>250 and c+(y_+hh/2-320)*h/640>CHIN: F.append((nm,int(A_*.6),(x,y_,w,hh)))   # 머리는 머리 전용 원화를 따르므로 몸 원화의 머리 너비와는 견주지 않는다
        pic=b.copy();F.sort(key=lambda q:-q[1])
        for i,(nm,sc,(x,y_,w,hh)) in enumerate(F[:7]):
            col={'구':(0,0,255),'튀':(0,140,255),'거':(255,0,255),'원':(255,200,0)}[nm[0]];cv2.rectangle(pic,(max(x-4,0),max(y_-4,0)),(x+w+4,y_+hh+4),col,2);OUTD.append(dict(부위=pn,방향=vn,문제=nm,크기=int(sc),자리=[int(cx+(x+w/2-240)*h/640),int(c+(y_+hh/2-320)*h/640)],칸=[round(float(w*h/640),1),round(float(hh*h/640),1)]))
        row+=[a,pic]
    rows.append(np.hstack(row))
KP=[]
for q in sorted(OUTD,key=lambda q:-q['크기']):   # 부위 사진이 서로 겹치므로 같은 자리의 같은 흠은 한 번만 센다
    if not any(q['방향']==r['방향'] and q['문제']==r['문제'] and q['부위']!=r['부위'] and abs(q['자리'][0]-r['자리'][0])<14 and abs(q['자리'][1]-r['자리'][1])<14 for r in KP): KP.append(q)
OUTD=KP
OUTD.sort(key=lambda q:-q['크기']);tot=sum(min(q['크기'],3000) for q in OUTD);sc=round(100*np.exp(-tot/60000),1);json.dump(dict(흠집점수=sc,빠짐=int(sum(min(q['크기'],3000) for q in MISS)),빠진곳=sorted(MISS,key=lambda q:-q['크기']),문제=OUTD),open(D+'defects.json','w'),ensure_ascii=False,indent=1)
cv2.imwrite('inspect_%s.jpg'%k,cv2.resize(np.vstack(rows),None,fx=.62,fy=.62,interpolation=cv2.INTER_AREA),[1,90]);print('마감 점수 %.0f, 문제 %d곳, 빠진 것 %d'%(sc,len(OUTD),sum(min(q['크기'],3000) for q in MISS)))
for q in sorted(MISS,key=lambda q:-q['크기'])[:5]: print('  빠짐:',q['부위'],q['방향'],q['재질'],q['크기'],q['자리'])
for q in OUTD[:12]: print(' ',q['부위'],q['방향'],q['문제'],q['크기'],q['자리'])

"""머리 원화(왼쪽 = 옆, 오른쪽 = 정면)에서 잰 표식과 폭·귀·무늬. 좌표는 그림 가로 1000 눈금(세로도 같은 자).
HEAD: 종 → 코끝(옆), 눈(옆), 정면 눈 사이 반폭, 주둥이 반폭, 왼귀 뿌리·끝(정면)·반폭"""
import numpy as np,os
from scipy import ndimage as nd
H_={'dog':((22,365),(180,262),62,48,(660,170),(590,360),55),'cat':((40,435),(155,330),95,85,(612,195),(545,42),78),'cow':((28,440),(225,278),95,66,(648,225),(526,215),62),'horse':((60,540),(245,308),92,62,(675,165),(683,32),44),
'sheep':((45,440),(250,292),97,55,(632,280),(526,276),45),'goat':((35,392),(215,258),102,55,(650,222),(530,125),62),'pig':((28,400),(237,292),90,64,(645,150),(572,335),70),'rabbit':((48,475),(220,372),90,58,(700,265),(598,26),60),
'deer':((32,455),(212,358),75,46,(668,295),(550,215),48),'moose':((30,425),(215,310),75,52,(668,275),(556,203),48),'reindeer':((30,455),(205,375),68,46,(680,335),(588,290),48),'zebra':((30,480),(215,318),80,55,(668,215),(635,75),50),
'bison':((28,400),(212,280),98,60,(628,262),(545,248),44),'buffalo':((60,395),(207,300),72,62,(648,330),(540,385),50),'ox':((35,460),(222,322),90,72,(645,295),(525,295),55),'hyena':((30,372),(170,295),65,55,(645,240),(598,120),68),
'cheetah':((30,365),(158,258),80,74,(615,195),(558,112),62),'wolf':((32,440),(212,305),65,52,(655,200),(620,78),66),'bear':((28,380),(188,292),68,62,(620,195),(588,112),64),'lion':((32,380),(178,272),72,76,(590,200),(552,135),58),
'tiger':((45,420),(198,290),75,78,(592,185),(552,80),66),'boar':((28,455),(272,290),68,58,(628,225),(588,98),58),'fox':((28,430),(210,332),68,42,(640,225),(578,80),70),'jaguar':((25,410),(172,285),83,78,(592,185),(553,103),62)}
EYE_R={'rabbit':30,'cat':27,'cow':24,'horse':25,'deer':22,'cheetah':24,'zebra':22,'ox':24,'tiger':20,'lion':20,'jaguar':21,'goat':20,'sheep':21,'fox':19}   # 눈동자 크기(기본 17)
SIDE={'cat':[(205,30,380,262)],'cow':[(318,170,470,305),(288,110,355,200)],'horse':[(222,30,365,200)],'sheep':[(308,215,435,325)],'goat':[(345,105,435,255),(205,65,460,170)],'rabbit':[(275,30,435,300)],'deer':[(305,185,425,335),(205,30,460,285)],'moose':[(285,160,405,300),(110,100,350,270)],
'reindeer':[(288,275,385,395),(120,30,475,318)],'zebra':[(198,85,315,255)],'bison':[(305,200,415,315),(265,95,350,245)],'buffalo':[(298,295,425,415),(180,150,425,300)],'ox':[(308,235,435,365),(200,90,420,262)],'hyena':[(222,110,345,315)],'cheetah':[(248,105,395,275)],'wolf':[(212,78,365,265)],
'bear':[(238,105,375,205)],'lion':[(228,125,355,255)],'tiger':[(250,78,415,265)],'boar':[(322,92,425,275)],'fox':[(222,78,405,285)],'jaguar':[(278,100,395,265)]}   # 옆그림의 귀·뿔 자리: 3D 귀가 따로 있으니 둘레 털로 메운다
_C={}
def sheet(n):
    from PIL import Image
    if n in _C: return _C[n]
    im=np.array(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ref',n+'_head.png')).convert('RGB').resize((1000,667),Image.LANCZOS)).astype(float)
    bg=np.median(np.concatenate([im[:12].reshape(-1,3),im[-12:].reshape(-1,3)]),0); d=np.abs(im-bg).max(2); sat=im.max(2)-im.min(2); fg=nd.binary_fill_holes(nd.binary_opening((d>26)|(sat>26),iterations=1)); lb,k=nd.label(fg); sz=nd.sum(fg,lb,range(1,k+1)); fg=np.isin(lb,[i+1 for i,v in enumerate(sz) if v>2500]); _C[n]=(im,fg); return im,fg
def fit(n,r):   # 몸 그림의 코·눈 → 머리 그림의 코·눈: 배율과 기울기
    h=H_[n]; a=np.array(h[0],float); b=np.array(h[1],float); p=np.array(r['nose'],float); q=np.array(r['eye'],float); u=q-p; v=b-a; k=np.linalg.norm(v)/np.linalg.norm(u); c=(u@v)/(np.linalg.norm(u)*np.linalg.norm(v)); s=(u[0]*v[1]-u[1]*v[0])/(np.linalg.norm(u)*np.linalg.norm(v)); R=np.array([[c,-s],[s,c]]); return k,R,lambda P:a+k*(np.asarray(P,float)-p)@R.T
def widths(n):   # 정면 그림의 줄마다 반폭(귀·뿔 뺀 얼굴)
    im,fg=sheet(n); f=fg[:,500:].copy(); L=46; yy,xx=np.mgrid[-L:L+1,-L:L+1]; f=nd.binary_opening(np.pad(f,60),xx*xx+yy*yy<=L*L)[60:-60,60:-60]; w=f.sum(1)/2.; y=np.arange(len(w)); ok=w>8; return nd.gaussian_filter1d(np.interp(y,y[ok],w[ok]),6)
def ear(n,rows=13,cols=11):   # 왼귀(그림 왼쪽 = 짐승 오른쪽) 윤곽을 뿌리→끝 줄마다 재서 격자로: [(x,y)] 그림 좌표
    im,fg=sheet(n); h=H_[n]; b,t=np.array(h[4],float),np.array(h[5],float); d=t-b; L=np.linalg.norm(d); d/=L; c=np.array([-d[1],d[0]]); G=np.zeros((rows,cols,2)); prev=None
    for i in range(rows):
        k=i/(rows-1); p=b+d*L*(k*.985); s=np.arange(-h[6]*1.15,h[6]*1.15+1); X=p[0]+c[0]*s; Y=p[1]+c[1]*s; m=nd.map_coordinates(fg.astype(float),[Y,X],order=1)>.5
        if m.any():
            j=np.argmin(np.abs(s)+(~m)*1e4); a_=j; b_=j
            while a_>0 and m[a_-1]: a_-=1
            while b_<len(s)-1 and m[b_+1]: b_+=1
            lo,hi=s[a_],s[b_]
        else: lo,hi=(prev if prev else (-4,4)); mid=(lo+hi)/2; lo,hi=mid-2,mid+2
        lim=h[6]; lo,hi=max(lo,-lim),min(hi,lim); prev=(lo,hi); G[i]=p+c*np.linspace(lo,hi,cols)[:,None]
    e=nd.gaussian_filter1d(np.stack([G[:,0],G[:,-1]],1),.8,axis=0,mode='nearest')
    for i in range(rows): G[i]=e[i,0]+(e[i,1]-e[i,0])*np.linspace(0,1,cols)[:,None]
    return G,L
FRONT_EYE={'cat','cheetah','jaguar','lion','tiger','wolf','fox','bear'}   # 앞을 보는 눈: 정면 그림의 눈만 쓴다. 나머지는 옆그림의 눈만(두 그림의 눈이 겹쳐 보이지 않게)
def texture(n,out,body,mask):   # 빈 곳은 가까운 털로, 빛깔은 몸 그림에 맞춘다. body = 몸 그림의 머리 자리 화소
    from PIL import Image
    im,fg=sheet(n); full=np.array(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ref',n+'_head.png')).convert('RGB').resize((1536,1024))).astype(float); f=np.array(Image.fromarray(fg).resize((1536,1024)))>0; f=nd.binary_erosion(f,iterations=4); ff=f.copy()
    for x0,y0,x1,y1 in SIDE.get(n,[]):
        yy,xx=np.mgrid[0:1024,0:1536]; cx,cy,rx_,ry_=(x0+x1)*.768,(y0+y1)*.768,(x1-x0)*.768*1.06,(y1-y0)*.768*1.06; f&=~((np.abs((xx-cx)/rx_)**3+np.abs((yy-cy)/ry_)**3)<1)
    a=full[:,:768][f[:,:768]]; b=body[mask]; ma,sa,mb,sb=a.mean(0),a.std(0),b.mean(0),b.std(0); g=np.clip(sb/np.maximum(sa,1),.75,1.3); full=full+((full-ma)*g+mb-full)*.80; ix=nd.distance_transform_edt(~f,return_distances=False,return_indices=True); full=full[ix[0],ix[1]]; far=nd.distance_transform_edt(~f); bl=nd.gaussian_filter(full,(14,14,0)); k=np.clip(far/22,0,1)[:,:,None]; full=full*(1-k)+bl*k
    t=H_[n]; yy,xx=np.mgrid[0:1024,0:1536]; R=EYE_R.get(n,17)*1.536*2.0; m=np.zeros(f.shape)
    for ex in([t[1][0]] if n in FRONT_EYE else [750-t[2],750+t[2]]): m=np.maximum(m,np.clip(1.6-np.hypot((xx-ex*1.536)/1.35,yy-t[1][1]*1.536)/R,0,1))
    hole=m>.05; ix=nd.distance_transform_edt(hole,return_distances=False,return_indices=True); fill=nd.gaussian_filter(full[ix[0],ix[1]],(9,9,0)); full=full*(1-m[:,:,None])+fill*m[:,:,None]; Image.fromarray(full.clip(0,255).astype('u1')).resize((1152,768),Image.LANCZOS).save(f'{out}/{n}_head.jpg',quality=88)

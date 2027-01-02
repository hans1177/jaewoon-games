import cv2, numpy as np
I=cv2.imread('wx_great_storm.png')[:,:,:3]; H,W=I.shape[:2]; F=I.astype(np.float32)/255
def poly(p,f=0):
    m=np.zeros((H,W),np.uint8); cv2.fillPoly(m,[np.array(p,np.int32)],255,cv2.LINE_AA); m=m.astype(np.float32)/255
    return cv2.GaussianBlur(m,(0,0),f) if f else m
L=cv2.cvtColor(F,cv2.COLOR_BGR2GRAY)
# ---- 땅(집·부두): 또렷한 앞층
prof=[(0,302),(48,302),(52,335),(70,350),(70,482),(103,540),(103,500),(110,498),(112,540),(137,560),(137,484),(172,484),(174,548),(190,565),(192,540),(208,540),(212,592),(262,588),(275,604),(310,606),(322,656),(353,660),(371,712),(440,712),(450,696),(464,698),(466,716),(497,748),(515,762),(553,770),(557,838),(606,846),(606,888),(520,885),(430,850)]
quay=[(520,885),(200,1010),(330,1000),(470,1080),(562,1096),(570,1190),(600,1290),(540,1330),(575,1375),(960,1499),(0,1499),(0,302)]
land=poly(prof+quay)
# GrabCut 으로 집 윤곽을 그림에 붙인다
gc=np.full((H,W),cv2.GC_BGD,np.uint8); b=cv2.dilate((land>.5).astype(np.uint8),np.ones((17,17))); s=cv2.erode((land>.5).astype(np.uint8),np.ones((17,17)))
gc[b>0]=cv2.GC_PR_BGD; gc[(land>.5)]=cv2.GC_PR_FGD; gc[s>0]=cv2.GC_FGD
top=I[:900].copy(); g=gc[:900].copy(); cv2.grabCut(top,g,None,np.zeros((1,65)),np.zeros((1,65)),4,cv2.GC_INIT_WITH_MASK)
lm=land.copy(); lm[:840]=np.isin(g[:840],[1,3]).astype(np.float32); lm=cv2.GaussianBlur(cv2.morphologyEx(lm,cv2.MORPH_OPEN,np.ones((3,3))),(0,0),1.1)
# ---- 배
sp=poly([(632,440),(740,418),(835,470),(900,540),(955,640),(992,730),(968,838),(880,846),(800,866),(722,872),(706,800),(636,682),(690,508)])
hull=poly([(714,800),(770,790),(900,778),(962,768),(985,735),(965,790),(958,838),(880,842),(800,862),(735,868),(714,845)])
bh=cv2.morphologyEx((L*255).astype(np.uint8),cv2.MORPH_BLACKHAT,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(27,27))).astype(np.float32)
th=cv2.morphologyEx((L*255).astype(np.uint8),cv2.MORPH_TOPHAT,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(27,27))).astype(np.float32)
rig=np.clip((bh-9)/22,0,1); rig[:478,:738]=0; rig*=1-poly([(600,400),(690,505),(735,440),(735,400)],2)
warm=np.clip((F[:,:,2]-F[:,:,0]-0.03)/0.10,0,1)     # 돛·깃발은 하늘보다 누렇다
sail=cv2.GaussianBlur(cv2.morphologyEx((warm*(sp>.5)>.35).astype(np.float32),cv2.MORPH_CLOSE,np.ones((5,5))),(0,0),1.0)
ship=np.clip(np.maximum.reduce([rig,sail,cv2.GaussianBlur(hull,(0,0),1.2)]),0,1)*cv2.GaussianBlur(sp,(0,0),3)
fade=np.clip((862-np.arange(H))/26,0,1)[:,None]; ship=ship*np.where(np.arange(H)[:,None]>820,fade,1)
# ---- 뒷그림: 배를 지우고 메운다
# 돛대·밧줄(가는 어둠)은 닫기 연산으로 하늘을 되살리고, 돛·선체만 메운다
cl=cv2.GaussianBlur(cv2.morphologyEx(I,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(33,33))),(0,0),5).astype(np.float32)
md=cv2.GaussianBlur(cv2.medianBlur(I,71),(0,0),8).astype(np.float32); cl=np.minimum(cl,md+14)*.5+md*.5
hole=((sail*sp>.2)|((sp>.5)&(np.arange(H)[:,None]>780)&(np.arange(H)[:,None]<850)&(hull>.2))).astype(np.uint8); hole=cv2.dilate(hole,np.ones((5,5)))
sm=cv2.resize(I,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA); hs=cv2.resize(hole,(sm.shape[1],sm.shape[0]),interpolation=cv2.INTER_NEAREST)
fill=cv2.resize(cv2.inpaint(sm,hs,6,cv2.INPAINT_TELEA),(W,H),interpolation=cv2.INTER_CUBIC)
g=np.random.default_rng(1).normal(0,5,(H,W,1)); fill=np.clip(fill+cv2.GaussianBlur(g,(0,0),1.2)[...,None]*2,0,255)
ra=np.clip(cv2.GaussianBlur(cv2.dilate(rig*sp,np.ones((5,5))),(0,0),2.5)*1.3,0,1)[...,None]*(np.arange(H)<800)[:,None,None]; bg=I*(1-ra)+cl*ra
a=cv2.GaussianBlur(hole.astype(np.float32),(0,0),3)[...,None]; bg=bg*(1-a)+(cl*.7+fill*.3 if False else np.where((np.arange(H)<800)[:,None,None],cl,fill))*a
# 땅 밑도 이웃 하늘·바다로 채워 흐를 때 집이 끌려 나오지 않게
lh=cv2.dilate((lm>.05).astype(np.uint8),np.ones((9,9)))
q=cv2.resize(bg.astype(np.uint8),None,fx=.25,fy=.25,interpolation=cv2.INTER_AREA); lq=cv2.resize(lh,(q.shape[1],q.shape[0]),interpolation=cv2.INTER_NEAREST)
f2=cv2.resize(cv2.inpaint(q,lq,5,cv2.INPAINT_TELEA),(W,H),interpolation=cv2.INTER_CUBIC)
a=cv2.GaussianBlur(lh.astype(np.float32),(0,0),2)[...,None]; bg=bg*(1-a)+f2*a
# ---- 붓결 따라 흐르는 방향
B=cv2.GaussianBlur(cv2.cvtColor(bg.astype(np.float32)/255,cv2.COLOR_BGR2GRAY),(0,0),2.0)
gx=cv2.Sobel(B,cv2.CV_32F,1,0); gy=cv2.Sobel(B,cv2.CV_32F,0,1)
s=16; Jx=cv2.GaussianBlur(gx*gx,(0,0),s); Jy=cv2.GaussianBlur(gy*gy,(0,0),s); Jz=cv2.GaussianBlur(gx*gy,(0,0),s)
th_=0.5*np.arctan2(2*Jz,Jx-Jy)+np.pi/2; fx,fy=np.cos(th_),np.sin(th_)
yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
sea=np.clip((yy-812)/10,0,1)
dx=np.where(sea>.5,-0.95,0.93); dy=np.where(sea>.5,0.30,-0.36)   # 구름은 오른쪽 위로, 파도는 왼쪽 부두로
sg=np.sign(fx*dx+fy*dy); fx,fy=fx*sg*.6+dx*.4,fy*sg*.6+dy*.4
fx=cv2.GaussianBlur(fx.astype(np.float32),(0,0),9); fy=cv2.GaussianBlur(fy.astype(np.float32),(0,0),9)
# ---- 물보라
spl=poly([(200,890),(250,820),(330,800),(430,850),(520,930),(600,1000),(700,1040),(740,1130),(690,1230),(600,1290),(560,1200),(560,1100),(470,1075),(330,995),(235,970)],16)
spl=np.clip(spl*1.3,0,1)*np.clip((cv2.GaussianBlur(L,(0,0),7)-0.12)/0.22,0,1); spl=cv2.GaussianBlur(spl,(0,0),4)
fall=poly([(465,1100),(562,1110),(600,1280),(540,1330),(430,1290)],8)*np.clip((L-0.12)/0.2,0,1)
# ---- 등불 빛이 닿는 곳
hsv=cv2.cvtColor(F,cv2.COLOR_BGR2HSV); wm=np.clip((F[:,:,2]-F[:,:,0]-0.10)/0.30,0,1); wm=cv2.GaussianBlur(wm,(0,0),2)
depth=np.clip(0.10+0.0*yy,0,1); depth=np.where(sea>.5,0.12+0.55*(yy-812)/(H-812),depth); 
ld=0.30+0.0*yy; ld=np.where(xx<190,0.75,0.30+0.0*xx); ld=np.maximum(ld,np.clip((yy-880)/500,0,1)*0.7+0.3); depth=depth*(1-lm)+ld*lm; depth=cv2.GaussianBlur(depth.astype(np.float32),(0,0),6)
cv2.imwrite('bg.png',bg.astype(np.uint8)); cv2.imwrite('ship.png',np.dstack([I,(ship*255).astype(np.uint8)])); cv2.imwrite('land.png',np.dstack([I,(lm*255).astype(np.uint8)]))
half=lambda m: cv2.resize(m.astype(np.float32),(W//2,H//2),interpolation=cv2.INTER_AREA)
u8=lambda m: np.clip(half(m)*255,0,255).astype(np.uint8)
cv2.imwrite('m1.png',np.dstack([u8(sea),u8(fy*.5+.5),u8(fx*.5+.5)]))      # r=fx g=fy b=sea
cv2.imwrite('m2.png',np.dstack([u8(depth),u8(wm),u8(spl)]))               # r=splash g=warm b=depth
cv2.imwrite('m3.png',np.dstack([u8(fall),u8(fall),u8(fall)]))
v=lambda p:cv2.resize(p,(420,600))
k=lambda a:v((np.dstack([a]*3)*255).astype(np.uint8))
cv2.imwrite('chk.png',np.hstack([v(bg.astype(np.uint8)),v((F*ship[...,None]*255+np.array([90,0,90])*(1-ship[...,None])).astype(np.uint8)),v((F*lm[...,None]*255+np.array([90,0,90])*(1-lm[...,None])).astype(np.uint8)),k(spl)]))

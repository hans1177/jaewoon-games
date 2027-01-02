# 얼굴 검사: 여섯 방향 사진에서 눈에 거슬리는 흠을 숫자로 찾는다
# 쓰는 법: python3 facecheck.py <이름> → sl/taw/<이름>/face.json, 불합격이면 끝 코드 1
import cv2,json,os,subprocess,sys,numpy as np
k=sys.argv[1];H=os.path.dirname(os.path.abspath(__file__));GO=next(p for p in (H+'/go.sh',os.path.join(H,'..','go.sh')) if os.path.exists(p));ANG=(0,45,90,135,-45,-90);png='fc_%s.png'%k
LT='--lite' in sys.argv   # --lite: 게임에 들어가는 가벼운 완성본(GLB)을 그대로 열어 같은 검사를 한다
if LT:
    T=os.environ.get('TAW',os.getcwd());ANG=(0,45,90,135,180,-90);subprocess.run('rm -f out/g_*; GLB=%s/out_%s.glb ANIMS=%s timeout 150 xvfb-run -a -s "-screen 0 800x600x24" %s --fixed-fps 20 --path sl res://taw/glb.tscn; cd out; montage %s -tile %dx -geometry 480x640+3+3 ../%s'%(T,k,','.join('idle:0.2:%d:1'%a for a in ANG),os.environ.get('GODOT','./godot'),' '.join('g_%d.png'%i for i in range(len(ANG))),len(ANG),png),shell=True,capture_output=True)
p='toon-idle:0.2';LT or subprocess.run(['bash',GO,','.join('%s:zoom:%d'%(p,a) for a in ANG),png,str(len(ANG))],env={**os.environ,'BIG':'2','CHAR':k},capture_output=True)
I=cv2.imread(png)
if I is None: sys.exit('사진을 못 뽑음')
os.remove(png);W=I.shape[1]/len(ANG);R=[];sh=dict(살=0,흰=0,가시=0,뜬=0);where={q:[] for q in sh}
def parts(m,lo,hi):
    n,l,s,c=cv2.connectedComponentsWithStats(m.astype(np.uint8),connectivity=8);return [(s[i],c[i],l==i) for i in range(1,n) if lo<=s[i,4]<=hi]
# 원화에도 삐친 끝이 있다: 원화 정면·옆 머리를 같은 크기로 줄여 같은 방법으로 잰 값이 허용치
def spikes(fg,hair,u):
    kz=int(13*u**.5)|1;h=fg.shape[0];op=cv2.morphologyEx(cv2.copyMakeBorder(fg.astype(np.uint8),40,40,40,40,cv2.BORDER_REPLICATE),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(kz,kz)))[40:-40,40:-40];return [(s,c) for s,c,m in parts((fg>0)&~(op>0)&hair&(np.arange(h)[:,None]<h*.45),int(50*u),int(9e9))]
ALLOW=0
try:
    rc=json.load(open(H+'/recipes/%s.json'%k));A=cv2.imread(rc['art']['face_sheet']);aw=A.shape[1]//3;h0=I.shape[0];u0=(h0*(W-8))/1e6;v=[]
    for j in (0,1):
        q=A[:,j*aw:(j+1)*aw].astype(int);m=(np.abs(q-np.median(q[3:20,3:20].reshape(-1,3),0)).max(2)>22).astype(np.uint8);ys=np.where(m.any(1))[0];xs=np.where(m[ys[0]:ys[0]+int(.35*len(ys))].any(0))[0];sc=(W*.62)/np.ptp(xs);t=cv2.resize(q.astype(np.uint8),None,fx=sc,fy=sc,interpolation=cv2.INTER_AREA);mm=cv2.resize(m,(t.shape[1],t.shape[0]))>0;top=int(ys[0]*sc);cut=t[max(top-20,0):top+h0];mm=mm[max(top-20,0):top+h0];v.append(sum(x[0][4] for x in spikes(mm,cut.mean(2)<115,u0))/u0)
    ALLOW=np.mean(v)*len(ANG)*1.25
except Exception as e: print('원화 가시 재기 건너뜀',e)
CB=[np.median(I[4:int(I.shape[0]*.05),int(i*W)+x0:int(i*W)+x0+int(W*.08)].reshape(-1,3),0) for i in range(len(ANG)) for x0 in (6,int(W*.9))];CB=np.array(CB);BG=CB[[np.sum(np.abs(CB-c).max(1)<14) for c in CB].index(max(np.sum(np.abs(CB-c).max(1)<14) for c in CB))]   # 배경색은 모든 사진의 위 모서리 가운데 가장 많이 나온 색(머리가 모서리를 가려도 헷갈리지 않게)
for a_i,a in enumerate(ANG):
    im=I[:,int(a_i*W)+4:int((a_i+1)*W)-4];h,w=im.shape[:2];u=(h*w)/1e6;f=im.astype(int);b,g,r=f[...,0],f[...,1],f[...,2];lum=f.mean(2);sat=f.max(2)-f.min(2)
    bg0=BG;bg=np.abs(f-bg0).max(2)<16;top=np.zeros((h,w),bool);top[:int(h*.78)]=True
    skin=(r>150)&(sat>62)&(r>g+28)&(g>b+12);hair=(lum<105)&(r>=b)&~skin;white=(lum>205)&(sat<40);flood=np.zeros((h+2,w+2),np.uint8)
    big=np.zeros((h,w),bool)
    for s,c,m in parts(hair,int(.06*h*w),int(9e9)): big|=m   # 눈썹·속눈썹은 머리카락이 아니다
    for s,c,m in parts(skin&top,int(45*u),int(5200*u)):   # 머리카락에 둘러싸인 살 조각
        ring=cv2.dilate(m.astype(np.uint8),np.ones((9,9)))>0;ring&=~m
        if big[ring].mean()>.80 and c[1]<h*.72: sh['살']+=s[4]/u;where['살'].append([a,int(c[0]),int(c[1])])
    for s,c,m in parts(white&top,int(14*u),int(6000*u)):   # 눈 흰자 둘레에 떨어져 나온 흰 실선
        t=s[4]/max(s[2],s[3]);
        if t<4.*u**.5 and max(s[2],s[3])>7*u**.5 and c[1]>h*.3: sh['흰']+=s[4]/u;where['흰'].append([a,int(c[0]),int(c[1])])
    fg=(~bg).astype(np.uint8)
    for s,c in spikes(fg,hair,u): sh['가시']+=s[4]/u;where['가시'].append([a,int(c[0]),int(c[1])])
    n,l,s,c=cv2.connectedComponentsWithStats(fg)
    for i in range(1,n):
        if s[i,4]>20*u and s[i,4]<h*w*.03 and s[i,0]>2 and s[i,1]>2 and s[i,0]+s[i,2]<w-2: sh['뜬']+=s[i,4]/u;where['뜬'].append([a,int(c[i][0]),int(c[i][1])])
for nm,key,lim in (('머리카락 속 살 조각','살',400),('눈 둘레 흰 실선','흰',40),('머리 가시','가시',int(max(500,ALLOW))),('떠 있는 조각','뜬',60)): R.append(dict(항목=nm,값=round(float(sh[key]),1),기준='%d 이하'%lim,합격=bool(sh[key]<=lim),넘침=round(max(0,sh[key]/lim-1),2),자리=where[key][:6]))
if LT:   # 눈 그림 칸이 작으면 확대했을 때 번진다
    import re;ap=H+'/atlas.py';mm=re.search(r"R\['eye'\]=\(\d+,\d+,(\d+),(\d+)\)",open(ap).read());ew=int(mm.group(1)) if mm else 76;R.append(dict(항목='눈 그림 가로(점)',값=ew,기준='256 이상',합격=ew>=256,넘침=round(max(0,1-ew/256),2),자리=[]))
    ok=all(r['합격'] for r in R);json.dump(dict(판정='합격' if ok else '불합격',검사=R),open('sl/taw/%s/lite.json'%k,'w'),ensure_ascii=False,indent=1);print('가벼운 모델 검사:','합격' if ok else '불합격')
    for r in R: print('  ','통과' if r['합격'] else '걸림',r['항목'],r['값'],'(기준 %s)'%r['기준'],r['자리'] or '')
    sys.exit(0 if ok else 1)
# 턱 밑: 턱 끝에서 목까지 안으로 들어간 깊이 (모양에서 직접 잰다)
o=json.load(open('sl/taw/%s/armor.json'%k));V=np.array(o['face']['v'],float).reshape(-1,3);J=json.load(open('sl/taw/%s/joints.json'%k));cx=J['head'][0];m=np.abs(V[:,0]-cx)<.015;ys=np.arange(J['head'][1]-.06,J['head'][1]+.10,.004)
fr=np.array([V[m&(np.abs(V[:,1]-y)<.004),2].max() if (m&(np.abs(V[:,1]-y)<.004)).any() else np.nan for y in ys]);ch=np.nanargmax(np.where(ys<J['head'][1]+.05,fr,np.nan)) if np.isfinite(fr).any() else 0
lo=[q for y,q in zip(ys,fr) if ys[ch]-.050<y<ys[ch]-.022 and np.isfinite(q)];d=(fr[ch]-min(lo))*1000 if lo else 0;need=18.   # 원화 윤곽에 맞춘 검병이 20.8mm. 그보다 조금 여유를 둔 값
R.append(dict(항목='턱 밑 들어간 깊이(mm)',값=round(float(d),1),기준='%.0f 이상'%need,합격=bool(d>=need),넘침=round(max(0,1-d/need),2),자리=[]))
ok=all(r['합격'] for r in R);json.dump(dict(판정='합격' if ok else '불합격',검사=R),open('sl/taw/%s/face.json'%k,'w'),ensure_ascii=False,indent=1);print('얼굴 검사:','합격' if ok else '불합격')
for r in R: print('  ','통과' if r['합격'] else '걸림',r['항목'],r['값'],'(기준 %s)'%r['기준'],r['자리'] or '')
sys.exit(0 if ok else 1)

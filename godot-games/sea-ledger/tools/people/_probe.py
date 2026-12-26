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
hd=w.head; eye=m.V[list(JV['joint-l-eye'])].mean(0); by=eye[1]+.62; tl=.16; hy=hd[:,1].max(); th,r,c=headring(m,w,by,tl,.13); N_=len(th)
print('eye',eye,'by',by,'hy',hy,'zmin',hd[:,2].min(),'zmax',hd[:,2].max(),'c',c,'r0',r[0],'r90',r[18],'r180',r[36])
for yy in np.arange(eye[1],hy+.01,.2):
 q=hd[np.abs(hd[:,1]-yy)<.12]; print(round(yy-eye[1],2),'x',round(np.abs(q[:,0]).max(),2),'z',round(q[:,2].min(),2),round(q[:,2].max(),2))

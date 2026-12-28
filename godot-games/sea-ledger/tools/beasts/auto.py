#!/usr/bin/env python3
"""자동 치수 재기: 옆모습 원화(머리 왼쪽, 1000×500 눈금)에서 네 다리를 따라 올라가 관절·몸통·굵기를 잰다. 손으로 찍는 것은 머리와 꼬리뿐.
python3 auto.py check  → 손으로 잰 종과 비교해 평균 오차를 보여 준다"""
import numpy as np,sys
def runs(row): c=np.where(row)[0]; return [(q[0],q[-1]) for q in np.split(c,np.where(np.diff(c)>2)[0]+1) if len(q)>3] if len(c) else []
def legs(fg):
    """다리마다 (바닥 y, [(y, 가운데 x, 폭)…]) 앞에서 뒤로"""
    h,w=fg.shape; kx,ky=1000/w,500/h; rows=np.flatnonzero(fg.any(1))
    if not rows.size: raise SystemExit('동물 윤곽이 없습니다: 원화를 다시 그려야 합니다')
    g=rows[-1]; best=None
    for up in(.045,.06,.08,.10,.12,.15):   # 다리 넷이 따로 잡히는 높이
        y0=int(g-up*h)
        if y0<0: break
        r=[q for q in runs(fg[y0]) if q[1]-q[0]>w*.008]
        if len(r)>=4: best=(up,sorted(r,key=lambda q:-(q[1]-q[0]))[:4]); break
    if best is None: raise SystemExit('다리 넷이 겹쳐 보입니다: 원화를 다시 그려야 합니다')
    up,r=best; y0=int(g-up*h); out=[]
    for a,b in sorted(r):
        cur=(a,b); tr=[(y0,(a+b)/2,b-a)]; bot=y0; c=(a+b)/2
        for y in range(y0+1,h):   # 발바닥
            q=[z for z in runs(fg[y]) if z[0]<=cur[1]+w*.03 and z[1]>=cur[0]-w*.03]
            if not q: break
            # 가까운 옆 다리로 넘어가지 않도록 이전 단면 중심을 따라간다.
            z=min(q,key=lambda t:abs(t[0]+t[1]-cur[0]-cur[1]))
            if z[0]>cur[1]+w*.003 or z[1]<cur[0]-w*.003: break
            bot=y; cur=z
        foot=cur; cur=(a,b); W=[b-a]
        for y in range(y0-1,int(h*.12),-1):
            q=[z for z in runs(fg[y]) if z[0]<=cur[1] and z[1]>=cur[0]]
            if not q: break
            z=min(q,key=lambda t:abs(t[0]+t[1]-cur[0]-cur[1])); wd=z[1]-z[0]
            if wd>2.3*np.median(W) and len(W)>h*.06: break
            cur=z; W.append(wd); tr.append((y,(z[0]+z[1])/2,wd))
        out.append(dict(bot=bot*ky,toe=foot[0]*kx,tr=np.array([(y*ky,x*kx,v*kx) for y,x,v in tr])))
    return out
def at(tr,y): i=int(np.argmin(np.abs(tr[:,0]-y))); return tr[i,1]
def column(fg,x,y=None):
    h,w=fg.shape
    if y is not None:
        r=[z for z in runs(fg[:,int(np.clip(x/1000*w,0,w-1))]) if z[0]*500/h<=y<=z[1]*500/h]
        if r: return r[0][0]*500/h,r[0][1]*500/h
    c=np.where(fg[:,int(np.clip(x/1000*w,0,w-1))])[0]; q=np.split(c,np.where(np.diff(c)>4)[0]+1)[0] if len(c) else [0]; return q[0]*500/h,q[-1]*500/h
def marks(fg,hand,front=None):
    """hand = 머리·꼬리(nose eye ear head neck2 neck1 tail1 tail5 …), m. 나머지를 채워 돌려준다"""
    L=legs(fg); F,B=L[:2],L[2:]; f=max(F,key=lambda q:q['bot']) if front is None else F[front]; b=max(B,key=lambda q:q['bot']); g=max(f['bot'],b['bot']); o=dict(hand,g=round(float(g)))
    belly=float(np.median([max(f['tr'][:,0].min(),b['tr'][:,0].min())])); leg=g-belly; P=lambda x,y:(round(float(x)),round(float(y)))
    xf,xb=at(f['tr'],belly+leg*.12),at(b['tr'],belly+leg*.12); D=xb-xf; tf,_=column(fg,xf+.10*D,belly-12); tb,_=column(fg,xb-.10*D,belly-12); df,db=belly-tf,belly-tb
    o['ftoe']=P(f['toe']+10,g-12); o['fpaw']=P(at(f['tr'],g-leg*.20),g-leg*.20); o['wri']=P(at(f['tr'],g-leg*.56),g-leg*.56); o['elb']=P(xf+.07*D,belly-.03*df); o['shl']=P(xf-.05*D,belly-.26*df); o['scap']=P(xf+.03*D,tf+.14*df)
    t=b['tr']; s=t[(t[:,0]>g-leg*.72)&(t[:,0]<g-leg*.42)]; k=s[np.argmax(s[:,1]+.10*(s[:,0]-s[:,0].mean()))] if len(s) else t[len(t)//2]; o['htoe']=P(b['toe']+10,g-12); o['hpaw']=P(at(t,g-leg*.20),g-leg*.20); o['hock']=P(k[1]+k[2]*.10,k[0]); o['knee']=P(o['hock'][0]-.17*D,belly-.02*db); o['hip']=P(o['knee'][0]-.02*D,tb+.46*db); o['pelvis']=P(o['hip'][0]-.03*D,tb+.32*db)
    o['chest']=P(o['elb'][0],tf+.42*df); c,p=np.array(o['chest'],float),np.array(o['pelvis'],float)
    for i,n in((1,'spine2'),(2,'spine1')): q=c+(p-c)*i/3; o[n]=P(*q)
    o['tz']=P(o['elb'][0]+.10*D,o['knee'][0]-.10*D)
    fw=f['tr'][(f['tr'][:,0]>g-leg*.50)&(f['tr'][:,0]<g-leg*.24)][:,2]; o['_leg']=float(np.median(fw))/2*o['m']; nr=[]
    for n in('neck1','neck2'):   # 목 두께: 그 자리 세로 폭
        h,w=fg.shape; q=[z for z in runs(fg[:,int(hand[n][0]/1000*w)]) if z[0]*500/h<=hand[n][1]+6 and z[1]*500/h>=hand[n][1]-6]; a,z=(q[0][0]*500/h,q[0][1]*500/h) if q else (0,2*o['_leg']/o['m']*2.4); nr.append(.5*(z-a)*o['m']); o['_c'+n]=(round((o['g']-(a+z)/2)*o['m'],4))
    o['_neck']=[round(float(x),4) for x in nr]; return o
if __name__=='__main__':
    import beast as B; keys='elb shl scap wri fpaw ftoe hip knee hock hpaw htoe pelvis chest spine1 spine2'.split(); al=[]
    for n in 'cow goat sheep cat dog wolf tiger'.split():
        r=B.REF[n]; fg=B.outline(n)[1]
        try: a=marks(fg,{k:r[k] for k in r if k not in keys})
        except SystemExit as e: print(n,e); continue
        d={k:np.hypot(a[k][0]-r[k][0],a[k][1]-r[k][1]) for k in keys}; al+=list(d.values()); print(n,'평균 %.0f/1000'%np.mean(list(d.values())),{k:int(v) for k,v in d.items() if v>28},'다리 반폭 %.3f'%a['_leg'],a['_neck'])
    print('전체 평균 오차 %.1f/1000'%np.mean(al))

#!/usr/bin/env python3
"""자동 치수 재기: 옆모습 원화(머리 왼쪽, 1000×500 눈금)에서 네 다리를 따라 올라가 관절·몸통·굵기를 잰다. 손으로 찍는 것은 머리와 꼬리뿐.
python3 auto.py check  → 손으로 잰 종과 비교해 평균 오차를 보여 준다"""
import numpy as np,sys
def runs(row): c=np.where(row)[0]; return [(q[0],q[-1]) for q in np.split(c,np.where(np.diff(c)>2)[0]+1) if len(q)>3] if len(c) else []
def legs(fg):
    """다리마다 (바닥 y, [(y, 가운데 x, 폭)…]) 앞에서 뒤로"""
    h,w=fg.shape; kx,ky=1000/w,500/h; rows=np.flatnonzero(fg.any(1))
    if not rows.size: raise SystemExit('동물 윤곽이 없습니다: 원화를 다시 그려야 합니다')
    g=rows[-1]; best=None; partial=None
    for up in(.045,.06,.08,.10,.12,.15):   # 다리 넷이 따로 잡히는 높이
        y0=int(g-up*h)
        if y0<0: break
        r=[q for q in runs(fg[y0]) if q[1]-q[0]>w*.008]
        # 발 근처에서 앞뒤 다리 묶음이 분리된 경우 겹친 다리를 억지로 나누지 않는다.
        if partial is None and 2<=len(r)<=3:
            gap=max(b[0]-a[1] for a,b in zip(r,r[1:]))
            if gap>w*.16: partial=(up,r)
        if len(r)>=4: best=(up,sorted(r,key=lambda q:-(q[1]-q[0]))[:4]); break
    if partial and (best is None or best[0]>=.10): best=partial
    if best is None: raise SystemExit('앞뒤 다리를 구분할 수 없습니다')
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
def marks(fg,hand,front=None,*,hoof=False):
    """hand = 머리·꼬리(nose eye ear head neck2 neck1 tail1 tail5 …), m. 나머지를 채워 돌려준다"""
    L=legs(fg)
    split=2 if len(L)==4 else 1+int(np.argmax(np.diff([q['tr'][0,1] for q in L])))
    F,B=L[:split],L[split:]
    # 접지 높이가 거의 같으면 이동 방향으로 뻗은 발을 택한다.
    f=max(F,key=lambda q:q['bot'])
    if front is not None and len(F)>1: f=F[front]
    elif f['bot']-F[0]['bot']<=2: f=F[0]
    b=max(B,key=lambda q:q['bot'])
    if b['bot']-B[-1]['bot']<=2: b=B[-1]
    g=max(f['bot'],b['bot']); o=dict(hand,g=round(float(g)))
    # 두 다리가 합쳐지면 추적이 배 아래에서 일찍 끝난다. 이때 몸통 중앙의 아랫선을 함께 쓴다.
    yf,yb=f['tr'][-1,0],b['tr'][-1,0]
    belly=max(yf,yb)
    if abs(yf-yb)>45:
        middle=(f['tr'][-1,1]+b['tr'][-1,1])/2
        _,edge=column(fg,middle)
        if 0<edge<belly: belly=max(min(yf,yb),edge)
    leg=g-belly; P=lambda x,y:(round(float(x)),round(float(y)))
    xf,xb=at(f['tr'],belly+leg*.12),at(b['tr'],belly+leg*.12); D=xb-xf; tf,_=column(fg,xf+.10*D,belly-12); tb,_=column(fg,xb-.10*D,belly-12); df,db=belly-tf,belly-tb
    # 팔꿈치와 무릎은 몸통 안쪽에 둔다. 다리 길이와 몸통 깊이 중 짧은 쪽에 맞춘다.
    reach=min(leg,df,db)
    o['ftoe']=P(f['toe']+10,g-12)
    o['fpaw']=P(at(f['tr'],g-leg*.20),g-leg*.20)
    o['wri']=P(at(f['tr'],g-leg*.56),g-leg*.56)
    # 다리가 몸통 깊이에 비해 길면 팔꿈치가 배 밑선에 가까워진다.
    lift=.15*reach
    if hoof: lift-=min(.07*reach,.7*max(0.,leg-.8*df))
    o['elb']=P(xf+.07*D,belly-.03*df-lift)
    o['shl']=P(xf-.09*D,belly-.26*df-.15*reach)
    o['scap']=P(xf+.03*D,tf+.14*df)

    # 뒷발목은 가장 뒤로 튀어나온 한 점 대신 관절 주변 단면의 중앙값으로 잡는다.
    t=b['tr']
    ankle=g-.68*leg
    band=t[np.abs(t[:,0]-ankle)<=.08*leg]
    if not len(band): band=t[[np.argmin(np.abs(t[:,0]-ankle))]]
    hx=float(np.median(band[:,1]+.1*band[:,2]))
    o['htoe']=P(b['toe']+10,g-12)
    o['hpaw']=P(at(t,g-leg*.20),g-leg*.20)
    o['hock']=P(hx,ankle)
    # 앞쪽으로 굽은 무릎과 엉덩이 위치를 분리해 무릎 오차가 척추까지 전파되지 않게 한다.
    # 발굽 동물은 정강이가 더 수직이고, 발바닥으로 딛는 동물은 무릎이 더 앞으로 나온다.
    hip_x=hx-(.17 if hoof else .19)*D
    o['knee']=P(hip_x-(.03 if hoof else .09)*D,belly-.02*db-.17*reach)
    o['hip']=P(hip_x,tb+(.44 if hoof else .33)*db)
    o['pelvis']=P(hip_x-.03*D,tb+(.32 if hoof else .22)*db)
    o['chest']=P(o['elb'][0],tf+(.40 if hoof else .32)*df)
    c,p=np.array(o['chest'],float),np.array(o['pelvis'],float)
    # 가슴에서 골반까지의 기울기와 실제 몸통 단면으로 척추의 휨을 제한한다.
    sag=.06*reach if hoof else min(.14*reach,max(0.,c[1]-p[1]))
    for i,n in ((1,'spine2'),(2,'spine1')):
        u=i/3
        x,y=c+(p-c)*u
        top,bottom=column(fg,x,y)
        if top<y<bottom:
            y+=min(4*u*(1-u)*sag,max(0.,top+.41*(bottom-top)-y))
        o[n]=P(x,y)
    o['tz']=P(o['elb'][0]+.10*D,o['knee'][0]-.10*D)
    fw=f['tr'][(f['tr'][:,0]>g-leg*.50)&(f['tr'][:,0]<g-leg*.24)][:,2]
    if not fw.size: raise SystemExit('앞다리 굵기를 측정할 수 없습니다')
    o['_leg']=float(np.median(fw))/2*o['m']; nr=[]
    for n in('neck1','neck2'):   # 목 두께: 그 자리 세로 폭
        h,w=fg.shape; q=[z for z in runs(fg[:,int(hand[n][0]/1000*w)]) if z[0]*500/h<=hand[n][1]+6 and z[1]*500/h>=hand[n][1]-6]; a,z=(q[0][0]*500/h,q[0][1]*500/h) if q else (0,2*o['_leg']/o['m']*2.4); nr.append(.5*(z-a)*o['m']); o['_c'+n]=(round((o['g']-(a+z)/2)*o['m'],4))
    o['_neck']=[round(float(x),4) for x in nr]; return o
if __name__=='__main__':
    import beast as B; keys='elb shl scap wri fpaw ftoe hip knee hock hpaw htoe pelvis chest spine1 spine2'.split(); al=[]
    for n in 'cow goat sheep cat dog wolf tiger'.split():
        r=B.REF[n]; fg=B.outline(n)[1]
        try: a=marks(fg,{k:r[k] for k in r if k not in keys},hoof=B.SPEC[n].get("hoof",False))
        except SystemExit as e: print(n,e); continue
        d={k:np.hypot(a[k][0]-r[k][0],a[k][1]-r[k][1]) for k in keys}; al+=list(d.values()); print(n,'평균 %.0f/1000'%np.mean(list(d.values())),{k:int(v) for k,v in d.items() if v>28},'다리 반폭 %.3f'%a['_leg'],a['_neck'])
    print('전체 평균 오차 %.1f/1000'%np.mean(al))

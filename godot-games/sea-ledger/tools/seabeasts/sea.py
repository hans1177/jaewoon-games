#!/usr/bin/env python3
"""바다 괴물 머리·몸통 제작기. 옆모습 시트에서 위아래 윤곽을 재어 통을 세우고(코 = -z), 그림을 좌우에 입힌다.
사용: python3 sea.py <종|all> <출력>. ref/sheets.json: {종: {src, neck(자르는 x), size(머리 길이 m), wide[[x,비율]], top/bot[[x,y]] 덮어쓰기, eyes, horns, mouth[x0,y0,x1,y1], strip[u0,u1,v등,v배]}}  눈금 = 512"""
import json,sys,os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,'../beasts')); sys.path.insert(0,HERE)
from beast import V,nrm,ball,spike,Glb,sm
def mask(im):
    H,W=im.shape[:2]; k=np.concatenate([im[:10].reshape(-1,3),im[-10:].reshape(-1,3),im[:,:6].reshape(-1,3)]); bg=np.median(k,0); d=np.abs(im-bg).max(2); sat=im.max(2)-im.min(2)-(bg.max()-bg.min()); fg=(d>34)|(sat>34); fg=nd.binary_opening(fg,iterations=2); lb,n=nd.label(fg); fg=lb==1+np.argmax(nd.sum(fg,lb,range(1,n+1))); return nd.binary_fill_holes(nd.binary_closing(fg,iterations=3))
def make(name,out):
    s=SH[name]; I0=Image.open(f'{HERE}/ref/{name}.png').convert('RGB'); imF=np.array(I0.resize((1024,1024),Image.LANCZOS)).astype(float); fgF=mask(imF); im=np.array(I0.resize((512,512),Image.LANCZOS)).astype(float); fg=nd.zoom(fgF.astype(float),.5,order=1)>.5; xs=np.nonzero(fg.any(0))[0]; x0=s.get('nose',xs[0]+2); x1=s['neck']; X=np.linspace(0,1,s.get('rings',72))**1.15*(x1-x0)+x0; top=np.array([np.nonzero(fg[:,int(x)])[0].min() if fg[:,int(x)].any() else np.nan for x in X]); bot=np.array([np.nonzero(fg[:,int(x)])[0].max() if fg[:,int(x)].any() else np.nan for x in X])
    for a,k in((top,'top'),(bot,'bot')):
        ok=~np.isnan(a); a[:]=np.interp(X,X[ok],a[ok])
        if s.get(k):
            q=np.array(s[k],float); m=(X>=q[0,0])&(X<=q[-1,0]); a[m]=np.interp(X[m],q[:,0],q[:,1])
    top=nd.gaussian_filter1d(nd.median_filter(top,5,mode='nearest'),1.2,mode='nearest'); bot=nd.gaussian_filter1d(nd.median_filter(bot,5,mode='nearest'),1.2,mode='nearest'); mpp=s['size']/(x1-x0); q=np.array(s['wide'],float); wd=np.interp(X,q[:,0],q[:,1]); cy=(top[-1]+bot[-1])/2; nk=(bot[-1]-top[-1])/2*mpp
    # 둘레: 위쪽은 조금 좁고 아래턱은 둥글게
    na=36; th=np.linspace(0,2*np.pi,na,endpoint=False); P=[];U=[]; ex=2/s.get('square',2.4)
    for i,x in enumerate(X):
        hh=(bot[i]-top[i])/2; my=(bot[i]+top[i])/2; hw=hh*wd[i]
        for a in th:
            cs,sn=np.cos(a),np.sin(a); px=np.sign(sn)*abs(sn)**ex*hw*(1-.16*max(0,cs)); py=np.sign(cs)*abs(cs)**ex*hh; P.append(V(px*mpp,-(my-py-cy)*mpp,(x-x1)*mpp)); U.append((x/512,(my-py)/512))
    # 목 끝: 공처럼 말아 몸 속으로 넣는다(고개를 꺾어도 틈이 없다). 그림은 되짚어 이어진다
    L0=np.array(P[-na:]); L1=U[-na:]; c0=L0.mean(0)
    for ph in np.radians([18,36,54,72,86]):
        zb=np.sin(ph)*nk*.95
        for q_,u_ in zip(L0,L1): P.append(c0+(q_-c0)*np.cos(ph)+V(0,0,zb)); U.append((u_[0]-zb/mpp/512,u_[1]))
    P=np.array(P); U=np.array(U); nr=len(X)+5; T=[]
    for i in range(nr-1):
        for j in range(na): a,b,c,d=i*na+j,i*na+(j+1)%na,(i+1)*na+j,(i+1)*na+(j+1)%na; T+= [(a,b,c),(b,d,c)]
    k=len(P); P=np.concatenate([P,P[:na].mean(0,keepdims=True)-V(0,0,.02*s['size'])]); U=np.concatenate([U,U[:na].mean(0,keepdims=True)]); T+=[(k,(j+1)%na,j) for j in range(na)]; T=np.array(T)
    fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); c=P[T].mean(1); ax=np.stack([0*c[:,0],np.interp(c[:,2],P[:-1].reshape(nr,na,3)[:,0,2],P[:-1].reshape(nr,na,3).mean(1)[:,1]),c[:,2]],1)
    if (fn*(c-ax)).sum()<0: T=T[:,::-1]; fn=-fn
    n=np.zeros_like(P); [np.add.at(n,T[:,i],fn) for i in range(3)]; n=nrm(n+1e-12); side=np.abs(n[:,0])
    # 입: 그림의 입선 아래·입꼬리 앞은 아래턱(셰이더가 입꼬리 축으로 돌린다)
    jw=np.zeros(len(P)); hinge=V(0,0,0)
    if s.get('mouth'):
        a,b,c_,d=s['mouth']; px,py=U[:,0]*512,U[:,1]*512; line=b+(d-b)*np.clip((px-a)/(c_-a),0,1); jw=sm(-1.5,1.5,py-line)*sm(2,-2,px-c_); hinge=V(0,-(d-cy)*mpp,(c_-x1)*mpp)
    B=[]; w=lambda x,y:(V(0,-(y-cy)*mpp,(x-x1)*mpp))
    BJ=[]
    def add(g,col,jj=0.):
        BJ.append(np.full(len(g[0]),jj))
        p,t,m=g; f=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); t=t[:,::-1] if (f*m[t[:,0]]).sum()<0 else t; B.append((p,t,m,np.tile(V(*col),(len(p),1)) if np.ndim(col)==1 else col))
    def half(x,y): i=int(np.argmin(abs(X-x))); hh=(bot[i]-top[i])/2; my=(bot[i]+top[i])/2; c=np.clip(abs(y-my)/hh,0,.98); return hh*wd[i]*(1-c**(2/ex))**(ex/2)*mpp*(1-.16*max(0,(my-y)/hh))
    for ex_,ey,r,ic in s.get('eyes',[]):
        for sx in(1,-1): R=r*mpp; c=w(ex_,ey)+V(sx*(half(ex_,ey)-R*.35),0,0); g=ball(c,V(1,1,1)*R,nu=16,nv=22); k_=g[2]@nrm(V(sx,.05,-.35)); slit=np.abs((g[0]-c)@nrm(V(.35*sx,0,1.)))<R*.16; add(g,np.where(((k_>.80)&(slit|(k_>.97)))[:,None],V(.004,.004,.005),np.where((k_>.55)[:,None],V(*ic),V(.03,.03,.03))))
    for h in s.get('horns',[]):   # [x,y, 끝x,끝y, 옆으로 벌어짐, 굵기px, 휨x,휨y, 색]
        for sx in(1,-1): a=w(h[0],h[1])+V(sx*half(h[0],h[1])*.8,0,0); b=w(h[2],h[3])+V(sx*h[4]*mpp,0,0); add(spike(a,b,h[5]*mpp,seg=14,bend=V(sx*h[4]*.2*mpp,h[7]*mpp*-1,h[6]*mpp)),h[8])
    for q_ in s.get('teeth',[]):   # [x0,x1,개수,길이px,위(1)/아래(-1)]
        a,b,c_,d=s['mouth']
        for x in np.linspace(q_[0],q_[1],q_[2]):
            y=b+(d-b)*(x-a)/(c_-a)
            for sx in(1,-1): o=w(x,y)+V(sx*half(x,y)*.93,0,0); add(spike(o+V(0,.004*q_[4],0),o+V(0,-q_[4]*q_[3]*mpp,-q_[3]*.12*mpp),q_[3]*.24*mpp,seg=6,bend=V(0,0,0)),(.52,.47,.36),1. if q_[4]<0 else 0.)
    # 관: 뿔·코·수염. [x,y,굵기px,옆으로 px] 점들을 따라 훑고 그림을 옆에서 입힌다
    XP=[];XU=[];XT=[];XN=[]; tz=np.zeros(fg.shape,bool); yy,xx=np.mgrid[0:fg.shape[0],0:fg.shape[1]]; kk=fg.shape[1]/512
    for tb in s.get('tubes',[]):
        q=np.array(tb['p'],float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q[:,:2],axis=0),axis=1))]; from scipy.interpolate import PchipInterpolator as PI; m_=max(8,int(d[-1]/6)); q=PI(d,q,axis=0)(np.linspace(0,d[-1],m_)); tg=np.gradient(q[:,:2],axis=0); tg/=np.linalg.norm(tg,axis=1,keepdims=True); nn=np.stack([-tg[:,1],tg[:,0]],1); nk_=tb.get('n',10)
        for a_ in q: tz|=(xx/kk-a_[0])**2+(yy/kk-a_[1])**2<(a_[2]*1.25+2.5)**2
        for sx in((1,-1) if tb.get('both',True) else (1,)):
            b0=sum(len(x) for x in XP); pp=[];uu=[]
            for i in range(m_):
                for a in np.linspace(0,2*np.pi,nk_,endpoint=False): o=nn[i]*np.cos(a)*q[i,2]; pp.append(w(q[i,0]+o[0],q[i,1]+o[1])+V(sx*(q[i,3]+np.sin(a)*q[i,2])*mpp,0,0)); uu.append(((q[i,0]+o[0]*.8)/512,(q[i,1]+o[1]*.8)/512))
            tt=[]
            for i in range(m_-1):
                for k_ in range(nk_): a,b,c_,e=i*nk_+k_,i*nk_+(k_+1)%nk_,(i+1)*nk_+k_,(i+1)*nk_+(k_+1)%nk_; tt+=[(a,b,c_),(b,e,c_)]
            pp=np.array(pp); tt=np.array(tt); f_=np.cross(pp[tt[:,1]]-pp[tt[:,0]],pp[tt[:,2]]-pp[tt[:,0]]); ce=np.repeat(pp.reshape(m_,nk_,3).mean(1),nk_,0); n_=nrm(pp-ce+1e-9); 
            if (f_*n_[tt[:,0]]).sum()<0: tt=tt[:,::-1]
            XP.append(pp);XU.append(np.array(uu));XT.append(tt+b0);XN.append(n_)
    if XP:
        b0=len(P); P=np.concatenate([P]+XP); U=np.concatenate([U]+XU); T=np.concatenate([T]+[t+b0 for t in XT]); n=np.concatenate([n]+XN); e_=len(P)-b0; side=np.r_[side,np.ones(e_)]; jw=np.r_[jw,np.zeros(e_)]
    # 깃 판: 몸 윤곽 밖의 갈기·지느러미·턱수염. 양쪽으로 벌어지는 얇은 판 두 겹
    card=None
    if s.get('card'):
        cd=s['card']; tl=np.interp(np.arange(fg.shape[1])/kk,X,top)*kk; bl=np.interp(np.arange(fg.shape[1])/kk,X,bot)*kk; out_=np.maximum(tl[None]-yy,yy-bl[None]); mk=fg&(out_>-6*kk)&(~tz)&(xx/kk<x1+cd.get('over',0))&(xx/kk>cd.get('x0',0)); up=(tl[None]-yy)>-6*kk; st=cd.get('step',7); gx=np.arange(X[0]-4,x1+cd.get('over',0)+st,st); yr=np.nonzero(mk.any(1))[0]/kk; gy=np.arange(yr.min()-st,yr.max()+st,st); CP=[];CU=[];CT=[];CJ=[]
        for sx in(1,-1):
            ix={}
            for a,x in enumerate(gx[:-1]):
                for b,y in enumerate(gy[:-1]):
                    if not mk[int(max(0,y*kk)):int((y+st)*kk),int(max(0,x*kk)):int((x+st)*kk)].any(): continue
                    q=[]
                    for u,v in((a,b),(a+1,b),(a+1,b+1),(a,b+1)):
                        if (u,v) not in ix:
                            X_,Y_=gx[u],gy[v]; t_,b_=np.interp(X_,X,top),np.interp(X_,X,bot); o=max(t_-Y_,Y_-b_,0); base=half(float(np.clip(X_,X[0],X[-1])),float(np.clip(Y_,t_+2,b_-2)))*.75; ix[(u,v)]=len(CP); CP.append(w(X_,Y_)+V(sx*(base+cd.get('lean',.35)*o*mpp),0,0)); CU.append((X_/512,Y_/512)); CJ.append(1. if Y_>(t_+b_)/2 and X_<s['mouth'][2]+cd.get('jaw',0) else 0.)
                        q.append(ix[(u,v)])
                    CT+=[(q[0],q[1],q[2]),(q[0],q[2],q[3])]
        CP=np.array(CP);CT=np.array(CT);f_=np.cross(CP[CT[:,1]]-CP[CT[:,0]],CP[CT[:,2]]-CP[CT[:,0]]); cn=np.zeros_like(CP); [np.add.at(cn,CT[:,i],f_) for i in range(3)]; cn=nrm(cn+1e-9); cn=np.where((cn[:,:1]*CP[:,:1])<0,-cn,cn); cn=nrm(cn+V(0,.5,0)); card=(CP,CT,cn,np.array(CU),np.stack([np.ones(len(CP)),np.array(CJ)],1))
        al=nd.gaussian_filter(((nd.zoom(nd.binary_dilation(mk,iterations=2).astype(float),2,order=1)>.5)&fgF).astype(float),.7); cim=np.dstack([np.zeros(imF.shape),al*255]); q_=nd.binary_erosion(fgF,iterations=2); iy=nd.distance_transform_edt(~q_,return_distances=False,return_indices=True); cim[:,:,:3]=imF[iy[0],iy[1]]; os.makedirs(out,exist_ok=True); Image.fromarray(cim.clip(0,255).astype('u1')).resize((1024,1024),Image.LANCZOS).save(f'{out}/{name}_card.png')
    g=Glb(); j=g.j; j['nodes'].append({'name':name,'children':[]}); j.pop('animations',None); j.pop('skins',None)
    def mesh(nm,p,t,m,uv,uv2,col):
        f=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962); at={'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':f(m,'VEC3'),'TEXCOORD_0':f(uv,'VEC2'),'TEXCOORD_1':f(uv2,'VEC2'),'COLOR_0':f(np.concatenate([col,np.ones((len(p),1))],1),'VEC4')}
        j['materials'].append({'name':nm}); j['meshes'].append({'name':nm,'primitives':[{'attributes':at,'indices':g.acc(np.ascontiguousarray(t).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(j['materials'])-1}]}); j['nodes'].append({'name':nm,'mesh':len(j['meshes'])-1}); j['nodes'][0]['children'].append(len(j['nodes'])-1)
    mesh('body',P,T,n,U,np.stack([side,jw],1),np.ones((len(P),3)))
    if card: mesh('card',card[0],card[1],card[2],card[3],card[4],np.ones((len(card[0]),3)))
    if B: o=np.cumsum([0]+[len(x[0]) for x in B[:-1]]); p=np.concatenate([x[0] for x in B]); mesh('bits',p,np.concatenate([x[1]+k for x,k in zip(B,o)]),np.concatenate([x[2] for x in B]),np.zeros((len(p),2)),np.stack([np.zeros(len(p)),np.concatenate(BJ)],1),np.concatenate([x[3] for x in B]))
    os.makedirs(out,exist_ok=True); g.save(f'{out}/{name}.glb'); ef=nd.binary_erosion(fgF,iterations=4); ix=nd.distance_transform_edt(~ef,return_distances=False,return_indices=True); Image.fromarray(imF[ix[0],ix[1]].clip(0,255).astype('u1')).resize((1024,1024),Image.LANCZOS).save(f'{out}/{name}_skin.jpg',quality=88)
    f=out+'/sea.json'; d=json.load(open(f)) if os.path.exists(f) else {}; e={'skin':name+'_skin.jpg','neck_r':round(float(nk),3),'hinge':[round(float(x),3) for x in hinge]}
    if 'strip' in s: e['strip_m']=round((s['strip'][1]-s['strip'][0])*512*mpp,3)
    for k_ in('strip','rep','tint','head'): 
        if k_ in s: e[k_]=s[k_]
    d[name]=e; json.dump(d,open(f,'w'),indent=1); print(name,len(T),'세모 목 반지름',round(float(nk),2))
if __name__=='__main__':
    SH=json.load(open(HERE+'/ref/sheets.json'))
    for x in (SH if sys.argv[1]=='all' else sys.argv[1].split(',')): make(x,sys.argv[2])

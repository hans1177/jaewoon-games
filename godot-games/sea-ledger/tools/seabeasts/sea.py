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
    s=SH[name]; im=np.array(Image.open(f'{HERE}/ref/{name}.png').convert('RGB')).astype(float); fg=mask(im); xs=np.nonzero(fg.any(0))[0]; x0=s.get('nose',xs[0]+2); x1=s['neck']; X=np.linspace(0,1,s.get('rings',72))**1.15*(x1-x0)+x0; top=np.array([np.nonzero(fg[:,int(x)])[0].min() if fg[:,int(x)].any() else np.nan for x in X]); bot=np.array([np.nonzero(fg[:,int(x)])[0].max() if fg[:,int(x)].any() else np.nan for x in X])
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
    P=np.array(P); U=np.array(U); nr=len(X); T=[]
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
    def add(g,col):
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
            for sx in(1,-1): o=w(x,y)+V(sx*half(x,y)*.93,0,0); add(spike(o+V(0,.004*q_[4],0),o+V(0,-q_[4]*q_[3]*mpp,-q_[3]*.12*mpp),q_[3]*.24*mpp,seg=6,bend=V(0,0,0)),(.52,.47,.36))
    g=Glb(); j=g.j; j['nodes'].append({'name':name,'children':[]}); j.pop('animations',None); j.pop('skins',None)
    def mesh(nm,p,t,m,uv,uv2,col):
        f=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962); at={'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':f(m,'VEC3'),'TEXCOORD_0':f(uv,'VEC2'),'TEXCOORD_1':f(uv2,'VEC2'),'COLOR_0':f(np.concatenate([col,np.ones((len(p),1))],1),'VEC4')}
        j['materials'].append({'name':nm}); j['meshes'].append({'name':nm,'primitives':[{'attributes':at,'indices':g.acc(np.ascontiguousarray(t).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(j['materials'])-1}]}); j['nodes'].append({'name':nm,'mesh':len(j['meshes'])-1}); j['nodes'][0]['children'].append(len(j['nodes'])-1)
    mesh('body',P,T,n,U,np.stack([side,jw],1),np.ones((len(P),3)))
    if B: o=np.cumsum([0]+[len(x[0]) for x in B[:-1]]); p=np.concatenate([x[0] for x in B]); mesh('bits',p,np.concatenate([x[1]+k for x,k in zip(B,o)]),np.concatenate([x[2] for x in B]),np.zeros((len(p),2)),np.zeros((len(p),2)),np.concatenate([x[3] for x in B]))
    os.makedirs(out,exist_ok=True); g.save(f'{out}/{name}.glb'); ef=nd.binary_erosion(fg,iterations=3); ix=nd.distance_transform_edt(~ef,return_distances=False,return_indices=True); Image.fromarray(im[ix[0],ix[1]].clip(0,255).astype('u1')).resize((1024,1024),Image.LANCZOS).save(f'{out}/{name}_skin.jpg',quality=88)
    f=out+'/sea.json'; d=json.load(open(f)) if os.path.exists(f) else {}; e={'skin':name+'_skin.jpg','neck_r':round(float(nk),3),'hinge':[round(float(x),3) for x in hinge]}
    for k_ in('strip','rep','tint','head'): 
        if k_ in s: e[k_]=s[k_]
    d[name]=e; json.dump(d,open(f,'w'),indent=1); print(name,len(T),'세모 목 반지름',round(float(nk),2))
if __name__=='__main__':
    SH=json.load(open(HERE+'/ref/sheets.json'))
    for x in (SH if sys.argv[1]=='all' else sys.argv[1].split(',')): make(x,sys.argv[2])

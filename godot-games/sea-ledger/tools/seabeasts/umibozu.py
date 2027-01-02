#!/usr/bin/env python3
"""우미보즈: 정면 원화의 윤곽을 돌려 세운 매끈한 검은 거인 + 빛나는 두 눈. 앞 = -z. 사용: python3 umibozu.py <출력>"""
import sys,json,numpy as np
from PIL import Image
from scipy import ndimage as nd
from sea import mask,HERE,Glb,nrm,V
out=sys.argv[1]; im=np.array(Image.open(HERE+'/ref/umibozu.png').convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(float); fg=mask(im); MPP=.0265; CX=511; ys=np.nonzero(fg.any(1))[0]; yt,yb=ys.min(),900; hw=nd.gaussian_filter1d(np.array([fg[y].sum()/2 for y in range(1024)]).astype(float),4); L=nd.gaussian_filter(im.mean(2),6)
rows=np.concatenate([yt+.5+(1-np.cos(np.linspace(0,np.pi/2,20)))*90,np.linspace(yt+96,yb,80)[1:]]); an=np.linspace(-np.pi,np.pi,129); P=[];U=[];W=[]
for y in rows:
    i=int(min(y,1023)); r=max(hw[i]*MPP,.04); h=(yb-y)*MPP
    for a in an:
        s,c=np.sin(a),np.cos(a); hunch=2.6*np.clip((h-8)/12,0,1)**1.3; P.append(V(s*r,h,-c*r*.86-hunch)); U.append(((CX+s*hw[i]*.97)/1024,min(y,yb-4)/1024)); W.append((np.clip(c*1.6,0,1),0))
P=np.array(P);U=np.array(U);W=np.array(W); na=129; nr=len(rows); i=np.arange(nr-1)[:,None]*na+np.arange(na-1)[None]; T=np.concatenate([np.stack([i,i+1,i+na],2).reshape(-1,3),np.stack([i+1,i+na+1,i+na],2).reshape(-1,3)]); f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); c=P[T].mean(1)
if (f*(c-V(0,8,0))).sum()<0: T=T[:,::-1]; f=-f
n=np.zeros_like(P); [np.add.at(n,T[:,k],f) for k in range(3)]; q=n.reshape(nr,na,3); e=q[:,0]+q[:,-1]; q[:,0]=e; q[:,-1]=e; n=nrm(q.reshape(-1,3)+1e-9); eye=[]
for x in(424,598): k=np.argmin((U[:,0]*1024-x)**2+(U[:,1]*1024-314)**2+(P[:,2]>0)*1e6); eye.append([round(float(v),3) for v in P[k]]+[round(float(v),3) for v in n[k]])
# 그려진 눈은 살색으로 지우고(입체 눈을 얹는다) 겉결만 쓴다
sk=im.copy(); bad=nd.binary_dilation((im.mean(2)>90)&fg,iterations=9)|~nd.binary_erosion(fg,iterations=6); ix=nd.distance_transform_edt(bad,return_distances=False,return_indices=True); sk=sk[ix[0],ix[1]]
g=Glb(); j=g.j; j['nodes'].append({'name':'umibozu','children':[1]}); j.pop('animations',None); j.pop('skins',None); fa=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962); at={'POSITION':g.acc(P.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':fa(n,'VEC3'),'TEXCOORD_0':fa(U,'VEC2'),'TEXCOORD_1':fa(W,'VEC2')}
j['materials'].append({'name':'body'}); j['meshes'].append({'name':'body','primitives':[{'attributes':at,'indices':g.acc(np.ascontiguousarray(T).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':0}]}); j['nodes'].append({'name':'body','mesh':0}); g.save(out+'/umibozu.glb'); Image.fromarray(sk.clip(0,255).astype('u1')).save(out+'/umibozu_skin.jpg',quality=90); f_=out+'/sea.json'; d=json.load(open(f_)); d['umibozu']={'eyes':eye,'tint':'8fa0b4'}; json.dump(d,open(f_,'w'),indent=1); print(len(T),P[:,1].max(),eye)

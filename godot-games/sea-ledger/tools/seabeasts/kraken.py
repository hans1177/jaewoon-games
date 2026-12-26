#!/usr/bin/env python3
"""크라켄 머리통: 정면 원화 한 장에서 윤곽·주름 높이를 재어 통을 세우고, 앞은 원화를 감아 입힌다(옆·뒤는 셰이더 살결로 이어진다). 앞 = -z
사용: python3 kraken.py <출력>"""
import sys,os,numpy as np,json
from PIL import Image
from scipy import ndimage as nd
from sea import mask,HERE,Glb,nrm,V
out=sys.argv[1]; I=Image.open(HERE+'/ref/kraken.png').convert('RGB').resize((1024,1024),Image.LANCZOS); im=np.array(I).astype(float); fg=mask(im); L=im.mean(2)
fg2=fg.copy(); fg2[690:]=nd.binary_closing(fg[690:],iterations=60)|fg[690:]
MPP=.0174; CX=511; yt=np.nonzero(fg.any(1))[0].min(); YN=690; Y0=2.0
hw=np.array([(np.nonzero(r)[0].max()-np.nonzero(r)[0].min())/2 if r.any() else 0 for r in fg2]); hw=nd.gaussian_filter1d(hw,5)
ef=nd.binary_erosion(fg,iterations=8); ix=nd.distance_transform_edt(~ef,return_distances=False,return_indices=True); imf=im[ix[0],ix[1]]; Lf=imf.mean(2)
rel=(nd.gaussian_filter(Lf,5)-nd.gaussian_filter(Lf,34)); rel=np.clip(rel/38,-1.3,1.1)
# 얼룩 때문에 생기는 가짜 높이는 정수리에서 줄인다
H_=lambda y:Y0+(YN-y)*MPP
rows=np.concatenate([yt+.5+(1-np.cos(np.linspace(0,np.pi/2,22)))*120,np.linspace(yt+128,930,118)[1:]]); ang=np.sign(np.linspace(-1,1,161))*np.abs(np.linspace(-1,1,161))**1.15*np.pi
P=[];U=[];W=[]
def wrap(a): s=np.abs(a); q=np.minimum(s,np.pi-s); return np.sign(a)*(np.sin(q)*.72+q/(np.pi/2)*.28)
def push(y,h,rx,rzf,rzb,sh,w0):
    for a in ang:
        s,c=np.sin(a),np.cos(a); u=wrap(a); xi=CX+u*hw[int(min(y,929))]*.985; yi=min(y,928.); front=np.clip((1.62-abs(a))/.55,0,1)*w0
        r=nd.map_coordinates(rel,[[yi],[xi]],order=1)[0]*front*(.22+.75*np.clip((y-330)/160,0,1)); x=s*rx; z=-c*(rzf if c>0 else rzb)+sh; n=nrm(V(s/max(rx,.1),0,-c/max(rzf,.1))); P.append(V(x,h,z)+n*r); U.append((xi/1024,yi/1024)); W.append((front,np.clip((2.-h)/6,0,1)))
for y in rows:
    r=hw[int(min(y,929))]*MPP; h=H_(y); up=np.clip((h-3)/10,0,1); push(y,h,max(r,.05),max(r,.05)*.94,max(r,.05)*(1.0+.45*up),4.2*up**1.4,1.)
hb=H_(930); rb=hw[925]*MPP
for t in np.linspace(.12,1,14): push(930,hb+(-6.2-hb)*t,rb+(12.8-rb)*t**1.2,rb*.94+(12.2-rb*.94)*t**1.2,rb+(12.2-rb)*t**1.2,0,1-t)
P=np.array(P);U=np.array(U);W=np.array(W); na=len(ang); nr=len(P)//na; i=np.arange(nr-1)[:,None]*na+np.arange(na-1)[None]; T=np.concatenate([np.stack([i,i+1,i+na],2).reshape(-1,3),np.stack([i+1,i+na+1,i+na],2).reshape(-1,3)])
f=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); c=P[T].mean(1)
if (f*(c-V(0,6,2))).sum()<0: T=T[:,::-1]; f=-f
n=np.zeros_like(P); [np.add.at(n,T[:,k],f) for k in range(3)]; g_=n.reshape(nr,na,3); e=g_[:,0]+g_[:,-1]; g_[:,0]=e; g_[:,-1]=e; n=nrm(g_.reshape(-1,3)+1e-9)
eye=[]
for ex,ey in((316,488),(709,488)):   # 원화 눈 자리의 겉면
    k=np.argmin((U[:,0]*1024-ex)**2+(U[:,1]*1024-ey)**2+(P[:,2]>0)*1e6); eye.append([round(float(v),3) for v in P[k]]+[round(float(v),3) for v in n[k]])
g=Glb(); j=g.j; j['nodes'].append({'name':'kraken','children':[1]}); j.pop('animations',None); j.pop('skins',None); fa=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962); at={'POSITION':g.acc(P.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':fa(n,'VEC3'),'TEXCOORD_0':fa(U,'VEC2'),'TEXCOORD_1':fa(W,'VEC2')}
j['materials'].append({'name':'body'}); j['meshes'].append({'name':'body','primitives':[{'attributes':at,'indices':g.acc(np.ascontiguousarray(T).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':0}]}); j['nodes'].append({'name':'body','mesh':0}); g.save(out+'/kraken.glb')
Image.fromarray(imf.clip(0,255).astype('u1')).save(out+'/kraken_skin.jpg',quality=90); f_=out+'/sea.json'; d=json.load(open(f_)); d['kraken']={'eyes':eye}; json.dump(d,open(f_,'w'),indent=1); print(len(T),eye)

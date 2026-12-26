#!/usr/bin/env python3
"""용 다리(하늘을 나는 용왕): 굽은 다리 + 네 발가락 + 발톱. 뿌리 = 원점, 아래 = -y, 앞 = -z. 길이 약 3.6. 사용: python3 leg.py <출력>"""
import sys,numpy as np
from sea import Glb,nrm,V
P=[];U=[];T=[];N=[];C=[]
def tube(pts,rad,n=10,uv=(0,1),col=(1,1,1)):
    pts=np.array(pts,float); b0=len(P); tg=np.gradient(pts,axis=0)
    for i,(p,r) in enumerate(zip(pts,rad)):
        t=nrm(tg[i]); x=nrm(np.cross(t,V(0,.3,1.)) if abs(t[2])<.95 else np.cross(t,V(0,1.,0))); y=np.cross(x,t)
        for k in range(n+1): a=2*np.pi*k/n; d=x*np.cos(a)+y*np.sin(a); P.append(p+d*r); N.append(d); U.append((uv[0]+(uv[1]-uv[0])*i/(len(pts)-1),k/n)); C.append(col)
    for i in range(len(pts)-1):
        for k in range(n): a=b0+i*(n+1)+k; b=a+1; c=a+n+1; d=c+1; q=[(a,b,c),(b,d,c)]; f=np.cross(P[b]-P[a],P[c]-P[a]); q=q if f@N[a]>0 else [(x,z,y) for x,y,z in q]; T.extend(q)
S=lambda a,b,c,n:[a*(1-t)**2+2*b*t*(1-t)+c*t*t for t in np.linspace(0,1,n)]
k=V(.25,-1.35,.75); an=V(.10,-2.65,-.25); tube(S(V(0,.25,0),V(.35,-.5,.35),k,8),np.linspace(.66,.38,8),uv=(0,.45)); tube(S(k+V(0,.12,.02),k+V(0,-.5,.10),an,8),np.array([.40,.36,.31,.27,.24,.22,.23,.28]),uv=(.4,.9))
for a,l in((-.55,.95),(-.05,1.1),(.45,.95),(2.75,.65)):
    d=V(np.sin(a),0,-np.cos(a)); q=S(an+V(0,.02,0),an+d*l*.55+V(0,.22,0),an+d*l+V(0,-.22,0),6); tube(q,[.17,.17,.15,.16,.13,.12],8,(.8,1.)); e=q[-1]; tube(S(e,e+d*.22+V(0,.02,0),e+d*.36+V(0,-.36,0),5),[.11,.09,.065,.035,.004],6,(.99,1.),(.10,.085,.06))
P=np.array(P);N=np.array(N);g=Glb(); j=g.j; j['nodes'].append({'name':'leg','children':[1]}); j.pop('animations',None); j.pop('skins',None); fa=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962)
at={'POSITION':g.acc(P.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':fa(N,'VEC3'),'TEXCOORD_0':fa(np.array(U),'VEC2'),'COLOR_0':fa(np.concatenate([np.array(C,float),np.ones((len(P),1))],1),'VEC4')}
j['materials'].append({'name':'leg'}); j['meshes'].append({'name':'leg','primitives':[{'attributes':at,'indices':g.acc(np.array(T).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':0}]}); j['nodes'].append({'name':'leg','mesh':0}); g.save(sys.argv[1]+'/dragon_leg.glb'); print(len(T))

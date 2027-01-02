# 손목 펴기: 손목이 쉬는 자세에서 얼마나 돌았는지 재고, 사람 범위를 넘는 만큼 팔뚝과 나눠 갖거나 편다
# python3 wrist_ease.py 안.glb 밖.glb [--max 20] [--clips idle,walk,run,ready] [--hand r,l] [--swap ready=block]
#   손목(굽힘)은 max 도까지만, 비틀림(팔뚝 축 돌림)은 그대로 둔다
import sys,os,json,struct
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from head_swap import load,acc
def qm(a,b):
    x1,y1,z1,w1=np.moveaxis(a,-1,0);x2,y2,z2,w2=np.moveaxis(b,-1,0);return np.stack([w1*x2+x1*w2+y1*z2-z1*y2,w1*y2-x1*z2+y1*w2+z1*x2,w1*z2+x1*y2-y1*x2+z1*w2,w1*w2-x1*x2-y1*y2-z1*z2],-1)
inv=lambda q:q*np.array([-1,-1,-1,1.])
def swing_twist(d,ax):
    p=(d[...,:3]@ax)[...,None]*ax;t=np.concatenate([p,d[...,3:]],-1);t/=np.linalg.norm(t,axis=-1,keepdims=True)+1e-12;return qm(d,inv(t)),t
def slerp(t,T,Q):
    i=np.clip(np.searchsorted(T,t)-1,0,len(T)-2) if len(T)>1 else 0
    if len(T)<2: return Q[0]
    f=np.clip((t-T[i])/max(T[i+1]-T[i],1e-9),0,1);a,b=Q[i],Q[i+1]*(1 if Q[i]@Q[i+1]>=0 else -1);q=a*(1-f)+b*f;return q/np.linalg.norm(q)
def elbow(J,B,ix,an,deg,h='r'):   # 팔꿈치를 앞으로 굽힌다(몸이 보는 앞쪽 = +z). 팔을 늘어뜨린 채 무기가 앞으로 뻗는 자세를 고친다
    N=J['nodes'];par={c:i for i,x in enumerate(N) for c in x.get('children',[])};n=ix.get('lowerarm_'+h)
    ch={c['target'].get('node'):c for c in an['channels'] if c['target']['path']=='rotation'}
    if n not in ch: return
    get=lambda k:(acc(J,B,an['samplers'][ch[k]['sampler']]['input']).ravel(),acc(J,B,an['samplers'][ch[k]['sampler']]['output']).astype(float)) if k in ch else (np.zeros(1),np.array([N[k].get('rotation',[0,0,0,1])],float))
    T,Q=get(n);chain=[];k=par.get(n)
    while k is not None: chain.append(get(k));k=par.get(k)
    r=np.radians(-deg)/2;R=np.array([np.sin(r),0,0,np.cos(r)]);out=[]
    for t,q in zip(T,Q):
        G=np.array([0,0,0,1.])
        for ct,cq in reversed(chain): G=qm(G,slerp(t,ct,cq))
        out.append(qm(inv(G),qm(R,qm(G,q))))
    o=np.array(out,np.float32);o/=np.linalg.norm(o,axis=1,keepdims=True)
    while len(B)%4: B.append(0)
    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':o.nbytes});B.extend(o.tobytes());J['accessors'].append({'bufferView':len(J['bufferViews'])-1,'componentType':5126,'count':len(o),'type':'VEC4'});sm=ch[n]['sampler'];an['samplers'].append({**an['samplers'][sm],'output':len(J['accessors'])-1});ch[n]['sampler']=len(an['samplers'])-1
def run(a,b,mx=20.,clips=('idle','walk','run','ready'),hands=('r',),swaps=(),bend={}):
    J,B=load(a);N=J['nodes'];ix={x.get('name'):i for i,x in enumerate(N)};rep=[]
    for s in swaps:   # 다른 동작으로 갈음: ready=block
        k,v=s.split('=');src=next((x for x in J['animations'] if x['name']==v),None)
        if src: J['animations']=[x for x in J['animations'] if x['name']!=k]+[{**json.loads(json.dumps(src)),'name':k}]
    for an in J['animations']:
        if an['name'] in bend: elbow(J,B,ix,an,bend[an['name']]);rep.append('%s 팔꿈치 %+.0f도'%(an['name'],bend[an['name']]))
    for h in hands:
        for pre in ('','rider_'):
            n=ix.get(pre+'hand_'+h)
            if n is None: continue
            rest=np.array(N[n].get('rotation',[0,0,0,1]),float);kid=[N[c] for c in N[n].get('children',[]) if 'middle' in (N[c].get('name') or '') or 'index' in (N[c].get('name') or '')];ax=np.array(kid[0]['translation'] if kid else [0,1,0],float);ax/=np.linalg.norm(ax)
            for an in J['animations']:
                if an['name'] not in clips: continue
                for c in an['channels']:
                    if c['target'].get('node')!=n or c['target']['path']!='rotation': continue
                    i=an['samplers'][c['sampler']]['output'];A=J['accessors'][i];q=acc(J,B,i).astype(float);q/=np.linalg.norm(q,axis=1,keepdims=True);d=qm(np.broadcast_to(inv(rest),q.shape),q);d=np.where(d[:,3:]<0,-d,d);sw,tw=swing_twist(d,ax);sw=np.where(sw[:,3:]<0,-sw,sw);ang=2*np.degrees(np.arccos(np.clip(sw[:,3],-1,1)));new=np.where(ang>mx,mx+(ang-mx)*.12,ang);f=np.radians(new)/2;s=np.linalg.norm(sw[:,:3],axis=1,keepdims=True);u=sw[:,:3]/np.maximum(s,1e-9);sw2=np.concatenate([u*np.sin(f)[:,None],np.cos(f)[:,None]],1);o=qm(np.broadcast_to(rest,q.shape),qm(sw2,tw)).astype(np.float32)
                    while len(B)%4: B.append(0)
                    J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':o.nbytes});B.extend(o.tobytes());J['accessors'].append({'bufferView':len(J['bufferViews'])-1,'componentType':5126,'count':len(o),'type':'VEC4'});an['samplers'][c['sampler']]={**an['samplers'][c['sampler']],'output':len(J['accessors'])-1};rep.append('%s %s %.0f→%.0f도'%(an['name'],h,ang.max(),new.max()))
    while len(B)%4: B.append(0)
    J['buffers'][0]['byteLength']=len(B);j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);open(b,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+bytes(B));print(os.path.basename(b),', '.join(rep))
if __name__=='__main__':
    g=lambda k,d:sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
    run(sys.argv[1],sys.argv[2],float(g('--max','20')),tuple(g('--clips','idle,walk,run,ready').split(',')),tuple(g('--hand','r').split(',')),[x for x in g('--swap','').split(',') if x],{x.split('=')[0]:float(x.split('=')[1]) for x in g('--elbow','').split(',') if x})

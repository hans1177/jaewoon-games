# 자세 고치기: pose_check 가 재는 것을 스스로 고치고 다시 잰다. python3 pose_fix.py 안.glb 밖.glb
#   ① 손목: 서 있는 동작 20도, 싸우는 동작 40도, 쓰러지는 동작 45도까지만(넘는 만큼 부드럽게 누름)  ② 발·몸이 바닥 아래로 내려간 순간 골반을 들어 올림(앞뒤로 부드럽게)
import sys,os,json,struct
import numpy as np
from scipy.ndimage import gaussian_filter1d,maximum_filter1d
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from head_swap import load,acc
from wrist_ease import qm,inv,swing_twist
import pose_check as pc
CALM=('idle','ready','walk','run');FALL=('death','death2','death3','death4','knockdown','getup','roll')
pc_lim=lambda n:20. if n in CALM else 45. if n in FALL else 40.
def add(J,B,o,typ):
    while len(B)%4: B.append(0)
    o=np.ascontiguousarray(o,np.float32);J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':o.nbytes});B.extend(o.tobytes());J['accessors'].append({'bufferView':len(J['bufferViews'])-1,'componentType':5126,'count':len(o),'type':typ});return len(J['accessors'])-1
def lows(J,B,an,T):   # 시각마다 발·몸에서 가장 낮은 점(무기·끈은 뺌)
    N=J['nodes'];P,G=pc.sample(J,B,an,T);y=np.full(len(T),9.)
    for x in N:
        if 'mesh' not in x or 'skin' not in x: continue
        sk=J['skins'][x['skin']];ib=acc(J,B,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);nm=np.array([N[i].get('name') or '' for i in sk['joints']])
        for p in J['meshes'][x['mesh']]['primitives']:
            a=p['attributes'];v=acc(J,B,a['POSITION']).astype(float);j=acc(J,B,a['JOINTS_0']).astype(int);w=acc(J,B,a['WEIGHTS_0']).astype(float);d=nm[j[np.arange(len(j)),w.argmax(1)]];m=~np.array([q.endswith(('hand_r','hand_l')) for q in d]);m&=np.arange(len(v))%max(1,len(v)//6000)==0;v,j,w=v[m],j[m],w[m];w/=w.sum(1,keepdims=True);hv=np.c_[v,np.ones(len(v))];Y=0
            for q in range(j.shape[1]): Y=Y+w[:,q]*np.einsum('vkb,vb->kv',np.einsum('vka,vab->vkb',G[np.array(sk['joints'])[j[:,q]]][:,:,1,:],ib[j[:,q]]),hv)
            y=np.minimum(y,np.percentile(Y,.15,axis=1))
    return y,G
def fix(a,b):
    J,B=load(a);N=J['nodes'];ix={x.get('name'):i for i,x in enumerate(N)};rep=[]
    if 'rider_hand_r' in ix: print('말 탄 병사는 손목만 고침')
    par={c:i for i,x in enumerate(N) for c in x.get('children',[])}
    for an in J['animations']:
        mx=pc_lim(an['name'])
        for h in 'rl':
            for pre in('','rider_'):
                n=ix.get(pre+'hand_'+h)
                if n is None: continue
                rest=np.array(N[n].get('rotation',[0,0,0,1]),float);kid=[N[c] for c in N[n].get('children',[]) if any(q in (N[c].get('name') or '') for q in('middle','index'))];ax=np.array(kid[0]['translation'] if kid else [0,1,0],float);ax/=np.linalg.norm(ax)
                for c in an['channels']:
                    if c['target'].get('node')!=n or c['target']['path']!='rotation': continue
                    q=acc(J,B,an['samplers'][c['sampler']]['output']).astype(float);q/=np.linalg.norm(q,axis=1,keepdims=True);d=qm(np.broadcast_to(inv(rest),q.shape),q);d=np.where(d[:,3:]<0,-d,d);sw,tw=swing_twist(d,ax);sw=np.where(sw[:,3:]<0,-sw,sw);g=2*np.degrees(np.arccos(np.clip(sw[:,3],-1,1)))
                    if g.max()<=mx+2: continue
                    k=mx*.6;new=np.where(g>k,k+(mx-k)*(1-np.exp(-(g-k)/(mx-k))),g);f=np.radians(new)/2;u=sw[:,:3]/np.maximum(np.linalg.norm(sw[:,:3],axis=1,keepdims=True),1e-9);o=qm(np.broadcast_to(rest,q.shape),qm(np.concatenate([u*np.sin(f)[:,None],np.cos(f)[:,None]],1),tw))
                    an['samplers'].append({**an['samplers'][c['sampler']],'output':add(J,B,o,'VEC4')});c['sampler']=len(an['samplers'])-1;rep.append('%s 손목%s %.0f→%.0f'%(an['name'],h,g.max(),new.max()))
        pv=ix.get('pelvis')
        if pv is None or 'rider_hand_r' in ix: continue
        c=next((c for c in an['channels'] if c['target'].get('node')==pv and c['target']['path']=='translation'),None)
        if c is None: continue
        t=acc(J,B,an['samplers'][c['sampler']]['input']).ravel().astype(float)
        T=np.linspace(t[0],t[-1],max(8,int((t[-1]-t[0])*30))) if len(t)>1 else t
        y,G=lows(J,B,an,T);need=np.maximum(-.004-y,0)
        if need.max()<.012: continue
        up=gaussian_filter1d(maximum_filter1d(need,5,mode='nearest'),2.,mode='nearest');up=np.maximum(up,need*.9);Mi=np.linalg.inv(G[par[pv]][0][:3,:3]);o=acc(J,B,an['samplers'][c['sampler']]['output']).astype(float)
        if len(t)<3: o=np.repeat(o[:1],len(T),0);ti=add(J,B,T.reshape(-1,1),'SCALAR');J['accessors'][ti].update(min=[float(T[0])],max=[float(T[-1])])
        else: ti=an['samplers'][c['sampler']]['input']
        u=np.interp(T if len(t)<3 else t,T,up);o=o+u[:,None]*Mi[:,1][None];an['samplers'].append({'input':ti,'interpolation':'LINEAR','output':add(J,B,o,'VEC3')});c['sampler']=len(an['samplers'])-1;rep.append('%s 바닥에서 %.0fmm 들어 올림'%(an['name'],up.max()*1000))
    while len(B)%4: B.append(0)
    J['buffers'][0]['byteLength']=len(B);j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);open(b,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+bytes(B));return rep
if __name__=='__main__': print(os.path.basename(sys.argv[2]),' / '.join(fix(*sys.argv[1:3])))

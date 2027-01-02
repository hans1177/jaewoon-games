# 쓰러지는 동작 만들기: 게임용 GLB(사람 뼈대)에 death2(무릎 꿇고 앞으로 쓰러짐)를 만들어 넣고, 공용 묶음에서 옮겨 온 동작이 제자리를 크게 벗어나지 않게 한다. 몸·피부·기존 동작은 그대로
# 쓰는 법: python3 death_clips.py 모델.glb 나갈파일.glb
import sys,json,struct,numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation as R
import os
import types;gm=types.ModuleType('gm');exec(open(os.environ.get('GAME_MODELS') or os.path.join(os.path.dirname(os.path.abspath(__file__)),'game_models.py')).read().split('\nmain(sys.argv')[0],gm.__dict__)   # 읽고 쓰는 함수만 빌린다
J,B=gm.read(sys.argv[1]);N=J['nodes'];nm={n.get('name'):i for i,n in enumerate(N)};sk=J['skins'][0];assert all(x['joints']==J['skins'][0]['joints'] for x in J['skins']),'뼈대가 여러 벌';jn=sk['joints'];par={c:i for i,n in enumerate(N) for c in n.get('children',[])}
T0={i:np.array(N[i].get('translation',[0,0,0]),float) for i in jn};Q0={i:R.from_quat(N[i].get('rotation',[0,0,0,1])) for i in jn};order=[];left=list(jn)
while left:
    for i in list(left):
        if par.get(i) not in left: order.append(i);left.remove(i)
def rawacc(i):
    a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];t={5126:np.float32,5123:np.uint16,5121:np.uint8,5125:np.uint32}[a['componentType']];k=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)[a['type']];o=v.get('byteOffset',0)+a.get('byteOffset',0);sz=np.dtype(t).itemsize*k;st=v.get('byteStride') or sz
    b=np.frombuffer(bytes(B[o:o+st*(a['count']-1)+sz]),np.uint8);return np.stack([np.frombuffer(b[q*st:q*st+sz].tobytes(),t) for q in range(a['count'])]) if st!=sz else np.frombuffer(b.tobytes(),t).reshape(-1,k)
def fk(q,t):
    G={}
    for i in order:
        p=par.get(i);P,X=G.get(p,(R.identity(),np.zeros(3)));G[i]=(P*q.get(i,Q0[i]),X+P.apply(t.get(i,T0[i])))
    return G
G0=fk({},{});b=lambda n:nm[n]
pr=[p for m in J['meshes'] for p in m['primitives']];V=[];W=[];JN=[]
for p in [x for x in pr if 'WEIGHTS_0' in x['attributes']]: a=p['attributes'];V.append(rawacc(a['POSITION']).astype(float));w=rawacc(a['WEIGHTS_0']).astype(float);W.append(w/np.maximum(w.sum(1,keepdims=True),1e-9));JN.append(rawacc(a['JOINTS_0']).astype(int))
V,W,JN=map(np.concatenate,(V,W,JN));IB=rawacc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
def skin(G,idx):
    M=np.stack([np.block([[G[i][0].as_matrix(),G[i][1][:,None]],[np.zeros((1,3)),np.ones((1,1))]])@IB[k] for k,i in enumerate(jn)]);v=np.c_[V[idx],np.ones(len(idx))];return np.einsum('nk,nkij,nj->ni',W[idx],M[JN[idx]],v)[:,:3]
top=np.array([jn[k] for k in JN[np.arange(len(V)),W.argmax(1)]]);hr=b('hand_r');hl=b('hand_l')
hands={i for i in jn if N[i].get('name','').split('_')[-1] in('r','l') and any(k in N[i]['name'] for k in('hand','thumb','index','middle','ring','pinky'))}
body=np.where(~np.isin(top,list(hands)))[0];body=body[::max(1,len(body)//2500)];P0=skin(G0,np.arange(len(V)))
def prop(h):   # 손에 든 무기의 긴 방향(손 기준). 손바닥에서 30cm 넘게 떨어진 점으로 잰다
    k=np.where(top==h)[0];d=P0[k]-G0[h][1] if len(k) else np.zeros((0,3));r=np.linalg.norm(d,axis=1) if len(k) else np.zeros(0)
    if (r>.3).sum()<8: return None
    f=d[r>.3];u=f[np.argmax(np.linalg.norm(f,axis=1))];return G0[h][0].inv().apply(u/np.linalg.norm(u))
props={h:prop(h) for h in(hr,hl)};X,Y,Z=np.eye(3);LIM=dict(death3=.6,death4=.6,knockdown=1.1,getup=.3,roll=1.5,slip=1.0,stagger=.5,counter=.5,clash=.05,parry=.2);side={s:np.sign(G0[b('thigh_'+s)][1][0]) or 1 for s in 'lr'}
def clip(K,D,yaw=None):   # K: 값 이름 → [(초, 각도)] , 몸 마디마다 세계 기준으로 숙인 각도를 준다
    n=int(D*30)+1;tt=np.linspace(0,D,n);val={k:PchipInterpolator(*zip(*v),extrapolate=False)(np.clip(tt,v[0][0],v[-1][0])) for k,v in K.items()};Qs={i:[] for i in jn};H=[]
    chain=[x for x in('spine_01','spine_02','spine_03','spine_04','spine_05') if x in nm]
    for f in range(n):
        g=lambda k:float(val[k][f]) if k in val else 0.;q={};W_={};y=R.from_rotvec(Y*np.radians(g('yaw')))
        pit=lambda d,roll=0.:y*R.from_rotvec(Z*np.radians(roll))*R.from_rotvec(X*np.radians(d))
        def put(i,Rw):   # 세계 회전 → 뼈 회전
            W_[i]=Rw;p=par.get(i);q[i]=W_.get(p,R.identity()).inv()*Rw
        for i in order:
            m=N[i].get('name','');p=par.get(i);base=G0[i][0]
            if m=='pelvis': put(i,pit(g('hip'),g('roll'))*base)
            elif m in chain: put(i,pit(g('hip')+(g('chest')-g('hip'))*(chain.index(m)+1)/len(chain),g('roll')*.6)*base)
            elif m.startswith('neck'): put(i,pit((g('chest')+g('head'))/2)*base)
            elif m=='head': put(i,pit(g('head'))*R.from_rotvec(Y*np.radians(g('turn')))*base)
            elif m in('thigh_l','thigh_r','calf_l','calf_r','foot_l','foot_r'): put(i,pit(g(m))*base)
            elif m[:-1] in('upperarm_','lowerarm_'):   # 팔: 앞으로 든 각도(f)와 옆으로 벌린 각도(o)로 방향을 정한다
                s=m[-1];c=b(('lowerarm_' if m[0]=='u' else 'hand_')+s);d0=G0[c][1]-G0[i][1];d0/=np.linalg.norm(d0);a,o=np.radians(g(m+'_f')),np.radians(g(m+'_o'));d1=np.array([side[s]*np.sin(o),-np.cos(o)*np.cos(a),np.cos(o)*np.sin(a)]);rot,_=R.align_vectors([d1,Z*.0+[0,0,.001]],[d0,[0,0,.001]]);ax=np.cross(d0,d1);l=np.linalg.norm(ax);rot=R.from_rotvec(ax/max(l,1e-9)*np.arctan2(l,d0@d1));put(i,y*rot*base)
            elif i in props and props[i] is not None and g('lay')>0:   # 쓰러지면 무기가 바닥에 눕도록 손목을 돌린다
                cur=W_[p]*Q0[i];u=cur.apply(props[i]);v=u.copy();v[1]=0
                if np.linalg.norm(v)<.15: v=np.array([side['r' if i==hr else 'l'],0,.4])
                v/=np.linalg.norm(v);ax=np.cross(u,v);l=np.linalg.norm(ax);put(i,R.from_rotvec(ax/max(l,1e-9)*np.arctan2(l,u@v)*g('lay'))*cur)
            else: put(i,W_.get(p,R.identity())*Q0[i])
        t={b('pelvis'):T0[b('pelvis')]+[0,0,0]};G=fk(q,t);lo=np.percentile(skin(G,body)[:,1],.3);t[b('pelvis')]=T0[b('pelvis')]+[0,-lo-.0,0];k_=('calf_l','calf_r') if g('knee')>.5 else ('foot_l','foot_r');H.append((t[b('pelvis')][1],np.mean([G[b(z)][1] for z in('foot_l','foot_r')],0),np.mean([G[b(z)][1] for z in('calf_l','calf_r')],0),g('knee')));[Qs[i].append(q[i].as_quat()) for i in jn]
    z=np.zeros(n);x=np.zeros(n)   # 디딘 자리(발 → 무릎)가 미끄러지지 않게 몸을 옮긴다
    for f in range(1,n): w=H[f][3];d=(H[f][1]-H[f-1][1])*(1-w)+(H[f][2]-H[f-1][2])*w;z[f]=z[f-1]-d[2];x[f]=x[f-1]-d[0]
    h=np.array([a[0] for a in H]);from scipy.ndimage import gaussian_filter1d as gf;h=np.maximum(gf(h,1.),h-.004);pos=np.stack([T0[b('pelvis')][0]+x,h,T0[b('pelvis')][2]+z],1)
    for i in jn:
        a=np.array(Qs[i])
        for f in range(1,n):
            if a[f]@a[f-1]<0:a[f]*=-1
        Qs[i]=a
    return tt,Qs,pos
def add(name,tt,Qs,pos):
    J['animations']=[a for a in J['animations'] if a['name']!=name];A=dict(name=name,channels=[],samplers=[]);ti=gm.put(J,B,tt.astype(np.float32)[:,None],'SCALAR')
    for i in jn:
        A['samplers'].append(dict(input=ti,output=gm.put(J,B,Qs[i],'VEC4'),interpolation='LINEAR'));A['channels'].append(dict(sampler=len(A['samplers'])-1,target=dict(node=i,path='rotation')))
    A['samplers'].append(dict(input=ti,output=gm.put(J,B,pos,'VEC3'),interpolation='LINEAR'));A['channels'].append(dict(sampler=len(A['samplers'])-1,target=dict(node=b('pelvis'),path='translation')));J['animations'].append(A)
    ang=max(np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(1)),0,1))).max() for q in Qs.values());print(name,'길이 %.2f초, 한 칸 최대 %.0f도'%(tt[-1],ang))
arm=lambda s,F,O,f,o:{'upperarm_%s_f'%s:F,'upperarm_%s_o'%s:O,'lowerarm_%s_f'%s:f,'lowerarm_%s_o'%s:o}
def front():   # 맞고 젖혀짐 → 무릎이 꺾임 → 잠깐 버팀 → 앞으로 엎어짐
    t=(0,.18,.62,1.02,1.42,1.56,2.1);k=lambda *v:list(zip(t,v));K=dict(hip=k(4,-9,6,10,76,88,88),chest=k(8,-20,20,30,80,90,90),head=k(6,-30,34,48,66,82,84),turn=k(0,8,0,-6,-30,-58,-60),thigh_l=k(-14,-16,2,6,74,87,87),thigh_r=k(8,4,-4,4,72,86,86),calf_l=k(4,22,84,90,90,91,91),calf_r=k(16,30,86,90,90,92,92),foot_l=k(0,4,70,90,120,140,142),foot_r=k(6,10,76,92,122,142,144),roll=k(0,3,-3,-5,-3,0,0),knee=[(0,0),(.35,0),(.62,1),(2.1,1)],lay=[(0,0),(1.0,0),(1.5,1),(2.1,1)])
    K.update(arm('l',k(20,48,14,10,84,91,91),k(22,46,16,12,24,38,40),k(48,70,24,18,94,90,90),k(10,30,8,6,10,12,12)));K.update(arm('r',k(24,40,12,8,70,88,88),k(24,50,20,16,46,62,64),k(50,62,20,14,84,90,90),k(8,34,12,10,40,52,54)));return clip(K,2.1)
ONLY=os.environ.get('ONLY')=='soften'   # 이미 있는 동작을 부드럽게만(언데드)
if not ONLY: add('death2',*front())
# 묶음에서 옮겨 온 동작: 게임에서는 자리가 정해져 있으니 몸이 멀리 날아가지 않게 줄인다
for A in J['animations']:
    if A['name'] not in LIM: continue
    for c in A['channels']:
        if c['target']['path']!='translation' or c['target']['node']!=b('pelvis'): continue
        z=A['samplers'][c['sampler']];v=gm.acc(J,B,z['output']).astype(float);o=v[:,[0,2]]-v[0,[0,2]];m=np.linalg.norm(o,axis=1).max();k=min(1.,LIM[A['name']]/max(m,1e-6));v[:,[0,2]]=v[0,[0,2]]+o*k;z['output']=gm.put(J,B,v,'VEC3');print(A['name'],'움직임 %.1f → %.1fm'%(m,m*k))
# 매우 부드럽게: 쓰러짐·넘어짐 동작에서 관절이 확 도는 순간은 시간을 늘여 고르게 하고, 움직임을 곡선으로 이은 뒤, 몸 겉면으로 바닥 높이를 다시 맞춘다
from scipy.ndimage import gaussian_filter1d as gf
def sample(A,t):
    Q={};pos=None
    for c in A['channels']:
        z=A['samplers'][c['sampler']];i=c['target']['node']
        if i not in jn: continue
        a=gm.acc(J,B,z['input'])[:,0].astype(float);v=gm.acc(J,B,z['output']).astype(float)
        if c['target']['path']=='rotation':
            v=v.copy()
            for f in range(1,len(v)):
                if v[f]@v[f-1]<0:v[f]*=-1
            q=np.stack([np.interp(t,a,v[:,k]) for k in range(4)],1);Q[i]=q/np.linalg.norm(q,axis=1,keepdims=True)
        elif c['target']['path']=='translation' and i==b('pelvis'): pos=np.stack([np.interp(t,a,v[:,k]) for k in range(3)],1)
    for i in jn:
        if i not in Q: Q[i]=np.repeat(Q0[i].as_quat()[None],len(t),0)
    return Q,pos if pos is not None else np.repeat(T0[b('pelvis')][None],len(t),0)
main_=[i for i in jn if N[i].get('name','').split('_')[0] in('pelvis','spine','thigh','calf','upperarm','lowerarm','neck','head','clavicle','foot')]
step=lambda q:np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(1)),0,1)))
def soften(A,limit,sig,tail):
    L=max(float(gm.acc(J,B,A['samplers'][c['sampler']]['input'])[-1,0]) for c in A['channels']);f0=120;t=np.linspace(0,L,int(L*f0)+1);Q,pos=sample(A,t)
    w0=max(step(Q[i]).max() for i in main_)*f0;acc0=max(np.abs(np.diff(step(Q[i]))).max() for i in main_)*f0
    Q={i:gf(q,sig*f0,axis=0,mode='nearest') for i,q in Q.items()};Q={i:q/np.linalg.norm(q,axis=1,keepdims=True) for i,q in Q.items()};low0=np.array([np.percentile(skin(fk({i:R.from_quat(q0) for i,q0 in zip(jn,[sample(A,np.array([x]))[0][i][0] for i in jn])},{b('pelvis'):sample(A,np.array([x]))[1][0]}),body)[:,1],.3) for x in np.linspace(0,L,13)]);pos=gf(pos,sig*f0*.8,axis=0,mode='nearest')
    w=np.max([step(Q[i]) for i in main_],0)*f0;slow=gf(np.maximum(1.,w/limit),.06*f0,mode='nearest');T=np.r_[0,np.cumsum(slow/f0)];D=T[-1]+tail;n=int(round(D*30))+1;tt=np.linspace(0,D,n);src=np.interp(tt,T,t)
    O={i:np.stack([np.interp(src,t,q[:,k]) for k in range(4)],1) for i,q in Q.items()};O={i:q/np.linalg.norm(q,axis=1,keepdims=True) for i,q in O.items()};P=np.stack([np.interp(src,t,pos[:,k]) for k in range(3)],1)
    lo=np.array([np.percentile(skin(fk({i:R.from_quat(O[i][f]) for i in jn},{b('pelvis'):P[f]}),body)[:,1],.3) for f in range(n)]);want=np.maximum(np.interp(src,np.linspace(0,L,13),low0),0.);want=np.where(want<.03,0.,want);P[:,1]+=gf(want-lo,1.2,mode='nearest')
    w1=max(step(O[i]).max() for i in main_)*30;name=A['name'];add(name,tt,O,P);print('  부드럽게',name,'길이 %.2f→%.2f초, 가장 빠른 관절 초당 %.0f→%.0f도'%(L,D,w0,w1))
assert not any(c['target']['path']=='weights' for a in J['animations'] for c in a['channels']),'모양 변형 동작은 다루지 않는다'
SOFT=dict(death=(330,.055,.12),death2=(300,.05,.15),death3=(330,.06,.12),death4=(340,.06,.12),knockdown=(430,.045,.05),getup=(330,.05,.0),roll=(560,.04,.0),stagger=(420,.04,.0))
for nm_ in list(SOFT):
    for A in [a for a in J['animations'] if a['name']==nm_]: soften(A,*SOFT[nm_])
while len(B)%4:B.append(0)
J['buffers'][0]['byteLength']=len(B);j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);d=b'glTF'+struct.pack('<II',2,28+len(j)+len(B))+struct.pack('<I',len(j))+b'JSON'+j+struct.pack('<I',len(B))+b'BIN\0'+bytes(B);open(sys.argv[2],'wb').write(d);print(sys.argv[2].split('/')[-1],'%.1fMB'%(len(d)/1e6))

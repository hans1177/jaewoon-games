# 다리 자세 다시 잡기: 상체 동작은 그대로 두고, 발을 바닥 정해진 자리에 붙인 채 다리만 다시 푼다
# 쓰는 법: leg_stance.py 모델.glb 나갈.glb bow attack,ready     (bow = 활 자세: 앞뒤로 어깨너비, 무릎은 거의 편다)
import sys,json,struct,types,os,numpy as np
from scipy.spatial.transform import Rotation as R
from scipy.ndimage import gaussian_filter1d as gf
gm=types.ModuleType('gm');exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'game_models.py')).read().split('\nmain(sys.argv')[0],gm.__dict__)
J,B=gm.read(sys.argv[1]);N=J['nodes'];nm={n.get('name'):i for i,n in enumerate(N)};par={c:i for i,n in enumerate(N) for c in n.get('children',[])};jn=J['skins'][0]['joints'];b=lambda x:nm[x]
T0=lambda i:np.array(N[i].get('translation',[0,0,0]),float);Q0=lambda i:R.from_quat(N[i].get('rotation',[0,0,0,1]))
def glob(i):
    p=par.get(i)
    if p not in jn: return Q0(i),T0(i)
    r,x=glob(p);return r*Q0(i),x+r.apply(T0(i))
# (앞뒤 m, 옆 m, 발끝 바깥으로 도는 각도, 다리 편 정도): 왼발이 앞
POSE={'bow':dict(l=(.21,.03,16),r=(-.21,-.03,58),open=.9955)}[sys.argv[3]]
Gr={x:glob(b(x)) for x in('pelvis','thigh_l','calf_l','foot_l','thigh_r','calf_r','foot_r')};ank=Gr['foot_l'][1][1];sd={s:np.sign(Gr['thigh_'+s][1][0]) or 1 for s in 'lr'};L1={s:np.linalg.norm(Gr['calf_'+s][1]-Gr['thigh_'+s][1]) for s in 'lr'};L2={s:np.linalg.norm(Gr['foot_'+s][1]-Gr['calf_'+s][1]) for s in 'lr'}
def turn(a,c):   # 방향 a 를 c 로 돌리는 가장 짧은 회전
    a=a/np.linalg.norm(a);c=c/np.linalg.norm(c);x=np.cross(a,c);l=np.linalg.norm(x);return R.from_rotvec(x/max(l,1e-9)*np.arctan2(l,a@c))
for A in J['animations']:
    if A['name'] not in sys.argv[4].split(','): continue
    ch={(c['target']['node'],c['target']['path']):A['samplers'][c['sampler']] for c in A['channels']};pv=b('pelvis');ti=gm.acc(J,B,ch[pv,'rotation']['input'])[:,0];n=len(ti)
    def get(i,p,d):
        if (i,p) not in ch: return np.repeat(np.atleast_2d(d),n,0)
        s=ch[i,p];x=gm.acc(J,B,s['input'])[:,0];v=gm.acc(J,B,s['output']).astype(float);return np.stack([np.interp(ti,x,v[:,k]) for k in range(v.shape[1])],1)
    pq=get(pv,'rotation',Q0(pv).as_quat());pt=get(pv,'translation',T0(pv));rp=glob(par[pv])[0] if par.get(pv) in jn else R.identity();mid=pt.mean(0);X=np.stack([np.clip((pt[:,0]-mid[0])*.4,-.03,.03)+T0(pv)[0],pt[:,1],np.clip((pt[:,2]-mid[2])*.5,-.04,.05)+T0(pv)[2]],1)
    out={b(x+s):[] for s in 'lr' for x in('thigh_','calf_','foot_')};Y=[];foot={s:np.array([sd[s]*abs(POSE[s][1]),ank,POSE[s][0]]) for s in 'lr'}
    for f in range(n):
        G=rp*R.from_quat(pq[f]);hmin=9
        for s in 'lr':
            h=G.apply(T0(b('thigh_'+s)));d=foot[s][[0,2]]-(X[f]+h)[[0,2]];r=POSE['open']*(L1[s]+L2[s]);hmin=min(hmin,ank+np.sqrt(max(r*r-d@d,.01))-h[1])
        Y.append(hmin)
    Y=gf(np.array(Y),3,mode='nearest');X[:,1]=Y
    for f in range(n):
        G=rp*R.from_quat(pq[f])
        for s in 'lr':
            t,c,o=b('thigh_'+s),b('calf_'+s),b('foot_'+s);h=X[f]+G.apply(T0(t));d=foot[s]-h;D=min(np.linalg.norm(d),(L1[s]+L2[s])*.999);u=d/np.linalg.norm(d);yaw=np.radians(POSE[s][2])*sd[s];fw=np.array([np.sin(yaw),0,np.cos(yaw)]);kn=np.array([np.sin(yaw*.35),0,np.cos(yaw*.35)]);pole=kn-u*(kn@u);pole/=np.linalg.norm(pole);a=(L1[s]**2-L2[s]**2+D*D)/(2*D);k=h+u*a+pole*np.sqrt(max(L1[s]**2-a*a,0))   # 무릎은 발끝 쪽으로 굽힌다
            base=R.from_rotvec([0,yaw,0]);gt=turn(base.apply(Gr['calf_'+s][1]-Gr['thigh_'+s][1]),k-h)*base*Gr['thigh_'+s][0];gc=turn(base.apply(Gr['foot_'+s][1]-Gr['calf_'+s][1]),foot[s]-k)*base*Gr['calf_'+s][0];go=base*Gr['foot_'+s][0]
            out[t].append((G.inv()*gt).as_quat());out[c].append((gt.inv()*gc).as_quat());out[o].append((gc.inv()*go).as_quat())
    tin=gm.put(J,B,ti[:,None],'SCALAR')
    def put(i,p,v,ty):
        if p=='rotation':
            v=np.array(v)
            for f in range(1,len(v)):
                if v[f]@v[f-1]<0:v[f]*=-1
        q=dict(input=tin,output=gm.put(J,B,v,ty),interpolation='LINEAR')
        if (i,p) in ch: ch[i,p].clear();ch[i,p].update(q)
        else: A['samplers'].append(q);A['channels'].append(dict(sampler=len(A['samplers'])-1,target=dict(node=i,path=p)))
    for i,v in out.items(): put(i,'rotation',v,'VEC4')
    put(pv,'translation',X,'VEC3')
    if 'ball_l' in nm:
        for s in 'lr': put(b('ball_'+s),'rotation',np.repeat(Q0(b('ball_'+s)).as_quat()[None],n,0),'VEC4')
    print('다리 다시 잡음',A['name'],'골반 높이 %.2f→%.2fm'%(pt[:,1].mean(),Y.mean()))
while len(B)%4:B.append(0)
J['buffers'][0]['byteLength']=len(B);j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);open(sys.argv[2],'wb').write(b'glTF'+struct.pack('<II',2,28+len(j)+len(B))+struct.pack('<I',len(j))+b'JSON'+j+struct.pack('<I',len(B))+b'BIN\0'+bytes(B))

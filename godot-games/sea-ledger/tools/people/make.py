from build import *
import stance, action, joints, daily
from PIL import Image
OUT=sys.argv[2] if len(sys.argv)>2 else 'out'; os.makedirs(OUT,exist_ok=True)
BODYF=[(q) for q,g in zip(BF,BG) if g=='body']; BVI=np.array(sorted({a for q in BODYF for a,_ in q}))
class Part:   # 정점 = 몸 정점 3개의 무게중심 + 치우침 → 체형이 바뀌면 같이 따라간다
    def __init__(s,name,P,uv,F,b,w,wt=None): s.name=name;s.P=P;s.uv=uv;s.F=F;s.b=b;s.w=w;s.wt=wt
def split(F,uvs):
    """(정점,uv) 짝마다 나누기"""
    k={};o=[];T_=[]
    for q in F:
        r=[]
        for c in q:
            if c not in k: k[c]=len(o); o.append(c)
            r.append(k[c])
        T_.append(r)
    return np.array(o),tris(T_)
class Maker:
    def __init__(s,sex):
        s.sex=sex; s.V,s.M=person(sex); s.gy=s.V[list(JV['joint-ground'])].mean(0)[1]; s.parts=[]
        s.tr=np.array(tris([[a for a,_ in q] for q in BODYF])); c=s.V[s.tr].mean(1); s.kd=cKDTree(c)
        n=np.cross(s.V[s.tr[:,1]]-s.V[s.tr[:,0]],s.V[s.tr[:,2]]-s.V[s.tr[:,0]]); s.tn=nrm(n)
    def bind(s,P):
        """아무 점이나 가까운 몸 세모에 붙이기"""
        _,ix=s.kd.query(P,k=6); w=np.zeros((len(P),6)); d=np.linalg.norm(P[:,None]-s.V[s.tr[ix]].mean(2),axis=2); w=1/(d+.02)**2; w/=w.sum(1,keepdims=True)
        return s.tr[ix].reshape(len(P),18),np.repeat(w/3,3,axis=1)
    def add(s,name,P,uv,F,b=None,w=None,wt=None,nv=None):
        """F: 면마다 (정점,uv) 짝. nv: 법선 계산용 (P,F)"""
        if b is None: b,w=s.bind(P)
        n=vnormals(P,tris([[a for a,_ in q] for q in F])) if nv is None else nv
        o,t=split(F,uv); vi=o[:,0]; ui=o[:,1]
        W4=(W[b]*w[:,:,None]).sum(1) if wt is None else wt
        W4=np.maximum(W4,0); s.parts.append(dict(name=name,p=P[vi]*S-np.array([0,s.gy*S,0]),n=n[vi],uv=np.stack([uv[ui,0],1-uv[ui,1]],1) if len(uv) else np.zeros((len(vi),2)),t=np.array(t),W=W4[vi],b=b[vi],w=w[vi]))
        return s.parts[-1]
    def clo(s,name,d,grow=0.0,keep=None):
        c=Clo(d); P=c.fit(s.V); F=c.f
        if keep is not None: F=[q for q in F if keep(P[[a for a,_ in q]].mean(0),(W[c.b[[a for a,_ in q]]]*np.maximum(c.w[[a for a,_ in q]],0)[:,:,None]).sum(1).mean(0))]
        if grow: P=P+vnormals(P,tris([[a for a,_ in q] for q in c.f]))*grow
        s.add(name,P,c.vt,F,c.b,np.where(np.abs(c.w).sum(1,keepdims=True)>0,c.w,0)); s.parts[-1]['clo']=c; return c,P
    def body(s,hide):
        F=[q for q in BODYF if not all(a in hide for a,_ in q)]
        nv=vnormals(s.V,tris([[a for a,_ in q] for q in BODYF]))
        b=np.repeat(np.arange(NV)[:,None],3,1); w=np.tile([1.,0,0],(NV,1)); s.add('body',s.V,BT,F,b,w,nv=nv); s.bodyF=F
    def glb(s,path,clips):
        g=Glb(); r=rig_of(s.V); H={n:r['head'][n]-np.array([0,s.gy*S,0]) for n in NAMES}; H['Root']=np.zeros(3); J=g.j
        J['nodes'].append({'name':'human','children':[1]}); 
        for n in NAMES:
            p=r['parent'][n]; J['nodes'].append({'name':n,'translation':(H[n]-(H[p] if p else 0)).tolist()})
        for n in NAMES:
            ch=[JI[c]+1 for c in NAMES if r['parent'][c]==n]
            if ch: J['nodes'][JI[n]+1]['children']=ch
        HH=joints.heads(H); base_=len(J['nodes'])   # 도우미 뼈는 53개 뒤에 붙인다
        for n in joints.HELP: J['nodes'].append({'name':n,'translation':(HH[n]-H[joints.PARENT[n]]).tolist()}); J['nodes'][JI[joints.PARENT[n]]+1].setdefault('children',[]).append(len(J['nodes'])-1)
        JX={**JI,**{n:base_-1+i for i,n in enumerate(joints.HELP)}}; ALL=NAMES+joints.HELP
        ib=np.tile(np.eye(4),(len(ALL),1,1)); 
        for n in ALL: ib[JX[n],3,:3]=-(H[n] if n in H else HH[n])   # 열 우선
        J['skins'].append({'joints':[i+1 for i in range(len(ALL))],'skeleton':1,'inverseBindMatrices':g.acc(ib.reshape(-1,16).astype('<f4'),'MAT4',5126)})
        kn=list(s.M); 
        for q in s.parts:
            WX=joints.weights(q['W'],q['p'],JI,H); top=np.argsort(-WX,1)[:,:4]; w=np.take_along_axis(WX,top,1); w/=np.maximum(w.sum(1,keepdims=True),1e-9); top=np.where(w>0,top,0)
            at={'POSITION':g.acc(q['p'].astype('<f4'),'VEC3',5126,True,34962),'NORMAL':g.acc(q['n'].astype('<f4'),'VEC3',5126,tgt=34962),'TEXCOORD_0':g.acc(q['uv'].astype('<f4'),'VEC2',5126,tgt=34962),'JOINTS_0':g.acc(top.astype('u1'),'VEC4',5121,tgt=34962),'WEIGHTS_0':g.acc(w.astype('<f4'),'VEC4',5126,tgt=34962)}
            if 'uv2' in q: at['TEXCOORD_1']=g.acc(q['uv2'].astype('<f4'),'VEC2',5126,tgt=34962)
            tg=[]; names=[]
            for k in kn:
                d=(s.M[k][q['b']]*q['w'][:,:,None]).sum(1)*S
                if q.get('nomorph') or np.abs(d).max()<4e-4: continue
                tg.append({'POSITION':g.sparse(d)}); names.append(k)
            J['materials'].append({'name':q['name'],'doubleSided':True})
            pr={'attributes':at,'indices':g.acc(q['t'].reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(J['materials'])-1}
            me={'name':q['name'],'primitives':[pr]}
            if tg: pr['targets']=tg; me['extras']={'targetNames':names}; me['weights']=[0]*len(tg)
            J['meshes'].append(me); J['nodes'].append({'name':q['name'],'mesh':len(J['meshes'])-1,'skin':0}); J['nodes'][0]['children'].append(len(J['nodes'])-1)
        r2={'names':NAMES,'parent':r['parent'],'head':H,'tail':r['tail']}
        info={}
        for nm,(f,seg,cyc) in clips.items():
            Q,root,sp,L,e=convert(f'cmu/{f}.bvh',r2,seg,cyc) if not f.startswith('ual:') else (lambda q:(q[0],q[1],q[3],q[2],0.))(daily.get(r2,f[4:]))
            if nm in('walk','run'): Q,root=stance.even(stance.soften(Q,2),root); Q,root=stance.gait(r2,Q,root,nm=='run'); Q,root=daily.torso(r2,Q,root,nm=='run',*((.13,.20,.035,.20) if nm=='run' else (.115,.17,.055,.045))); Q=stance.plant(r2,Q,root,sp,L)
            sets=[(nm,Q,root)]
            if nm=='idle': sets=[('idle'+('_'+k if k else ''),*stance.stand(r2,Q,root,k)) for k in ['']+stance.HOLDS]+[(k2,*stance.stand(r2,{n:q[:60] for n,q in Q.items()},root[:60],k2)) for k2 in ('fire','pfire')]
            for nm2,Q,root in sets:
                low=min(min(fk(r2,Q,root,t)[1][x+'_'+d][1]-H[x+'_'+d][1] for x in ('foot','ball') for d in 'lr') for t in range(len(root))); root=root.copy(); root[:,1]-=low if nm!='climb' else 0
                S2=[(nm2,Q,root)]+([(nm+'_'+k,*stance.carry(r2,Q,root,k)) for k in stance.HOLDS] if nm in('walk','run') else [])
                for nm3,Q3,ro in S2:
                    ti=g.acc(np.linspace(0,L if nm3 not in('fire','pfire') else 1.95,len(ro)).astype('<f4')[:,None].reshape(-1),'SCALAR',5126,True)
                    an={'name':nm3,'samplers':[],'channels':[]}
                    def ch(n,path_,a,ty): an['samplers'].append({'input':ti,'output':g.acc(a.astype('<f4'),ty,5126),'interpolation':'LINEAR'}); an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':JX[n]+1,'path':path_}})
                    for n,q_ in {**Q3,**joints.tracks(Q3,H)}.items(): ch(n,'rotation',q_,'VEC4')
                    ch('pelvis','translation',ro,'VEC3'); J['animations'].append(an)
            info[nm]={'speed':round(float(sp),3),'length':round(L,3),'loop_error':round(float(e),4)}
        paths={}; pz=stance.Pose(r2)
        def put(nm,Q,root,L):
            ti=g.acc(np.linspace(0,L,len(root)).astype('<f4').reshape(-1),'SCALAR',5126,True); an={'name':nm,'samplers':[],'channels':[]}
            def ch(n,path_,a,ty): an['samplers'].append({'input':ti,'output':g.acc(a.astype('<f4'),ty,5126),'interpolation':'LINEAR'}); an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':JX[n]+1,'path':path_}})
            for n,q_ in {**Q,**joints.tracks(Q,H)}.items(): ch(n,'rotation',q_,'VEC4')
            ch('pelvis','translation',root,'VEC3'); J['animations'].append(an)
        import pickle; pickle.dump(r2,open(f'rig_{s.sex}.pkl','wb'))
        import fight; FC=fight.all_clips(r2)
        def path_of(Q,root):   # 칼이 지나는 길
            pp=[]
            for t in range(len(root)):
                Gd,Pd=fk(r2,Q,root,t); o_=Pd['hand_r']+Gd['hand_r']@(pz.C['r'][0]+pz.C['r'][1]*.0245); d_=Gd['hand_r']@pz.K['r'][:,1]; pp+=[int(x) for x in np.round(np.concatenate([o_,d_])*1000)]
            return pp
        for nm,(Q,root,tv,L,x) in FC.items():
            put(nm,Q,root,L); info[nm]={'speed':0,'length':round(L,3),'loop_error':0,'swing':x.get('swing',[]),**{k:v for k,v in x.items() if k!='swing'}}
            if nm.endswith('_chain') or nm.startswith('ult_') or x.get('swing') and nm[-2:] in('_1','_2','_3') or nm in('parry','riposte'): paths[nm]=path_of(Q,root); info[nm]['go']=[int(round(v*1000)) for v in tv[::3,2]]
            if nm.startswith('dg_') and nm!='dg_fwd': Qm,rm=action.mirror(Q,root); put(nm+'_r',Qm,rm,L); info[nm+'_r']=dict(info[nm])
        for nm,(Q,root,L,sp_) in daily.clips(r2).items():
            low=min(min(fk(r2,Q,root,t)[1][x+'_'+d][1]-H[x+'_'+d][1] for x in ('foot','ball') for d in 'lr') for t in range(0,len(root),3)); root=root.copy(); root[:,1]-=low; put(nm,Q,root,L); info[nm]={'speed':round(sp_,3),'length':round(L,3),'loop_error':0}
        for nm,(base,keys,win) in action.A.items():
            if nm in FC: continue
            Q,root,_,L,_=action.play(r2,[(t,dict(k)) for t,k in keys],base); put(nm,Q,root,L); info[nm]={'speed':0,'length':round(L,3),'loop_error':0,'swing':win}
            if nm.endswith('_chain'): info[nm]['beats']=[list(map(float,x)) for x in action.CHAIN[nm[:-6]]]
            if nm.startswith('ult_'): info[nm]['charge'],info[nm]['slam']=[round(float(x),3) for x in action.ULT[nm[4:]]]
            if win or nm.endswith('_chain'):   # 칼이 지나는 길(손 자리 mm, 방향 x1000): 궤적 띠를 매끈하게 그리는 데 쓴다
                pp=[]
                for t in range(len(root)):
                    Gd,Pd=fk(r2,Q,root,t); o_=Pd['hand_r']+Gd['hand_r']@(pz.C['r'][0]+pz.C['r'][1]*.0245); d_=Gd['hand_r']@pz.K['r'][:,1]; pp+=[int(x) for x in np.round(np.concatenate([o_,d_])*1000)]
                paths[nm]=pp
            if nm.startswith('dg_'): Qm,rm=action.mirror(Q,root); put(nm+'_r',Qm,rm,L); info[nm+'_r']=dict(info[nm])
        json.dump(paths,open(os.path.join(os.path.dirname(path),f'swing_{s.sex}.json'),'w'),separators=(',',':'))
        g.save(path); s.r2=r2; return info
def fing(Q,n):   # 손가락: 힘 뺀 자연스러운 굽힘
    for sd,sg in (('l',-1),('r',1)):
        for f,k in (('index',.28),('middle',.36),('ring',.42),('pinky',.46),('thumb',.12)):
            for j in (1,2,3):
                a=sg*k*(1 if j>1 else .7); ax=np.array([0,0.35*0,1.0]) if f!='thumb' else np.array([0,1.0*-1,0])
                Q[f'{f}_0{j}_{sd}']=np.tile(np.append(ax*np.sin(a/2),np.cos(a/2)),(n,1))
